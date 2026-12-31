import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';
import '../map/map_paint.dart';
import '../map/map_raster.dart';
import '../map/map_view.dart';
import '../map/place_handles.dart';
import '../map/place_style.dart';
import '../routes.dart';
import '../state/editor_model.dart';
import '../state/robot_session.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/format.dart';
import 'editor_panels.dart';

/// Editing the room of a saved map: furniture, destinations, the charger and
/// no-go areas on the first tab, routes on the second. The robot is not
/// needed for it.
class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, this.mapName});

  /// The map to edit; null lets the user choose (the map in use, or the only
  /// map, is taken without asking).
  final String? mapName;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  String? _chosen;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).maps.refresh();
    });
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    final given = widget.mapName ?? _chosen;
    if (given != null && given.isNotEmpty) return _EditorBody(key: ValueKey(given), mapName: given);

    return ListenableBuilder(
      listenable: Listenable.merge([services.maps, session.status, session.link]),
      builder: (context, _) {
        final status = session.status.value;
        final store = services.maps;
        String? name;
        if (session.link.value == LinkState.online && status.isNavigation && status.activeMap.isNotEmpty) {
          name = status.activeMap;
        } else if (store.loaded && store.items.length == 1) {
          name = store.items.first.name;
        }
        if (name != null) return _EditorBody(key: ValueKey(name), mapName: name);

        final Widget body;
        if (!store.loaded) {
          body = store.error != null
              ? CenteredNote(
                  icon: Icons.cloud_off,
                  title: store.error!,
                  actions: [FilledButton(onPressed: store.refresh, child: const Text('もう一度読み込む'))],
                )
              : const CenteredNote(busy: true, title: '地図の一覧を読み込んでいます…');
        } else if (store.items.isEmpty) {
          body = CenteredNote(
            icon: Icons.map_outlined,
            title: 'まだ地図がありません',
            text: '先に「地図を作る」で地図を作ってください。',
            actions: [
              FilledButton.icon(
                onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.mapping),
                icon: const Icon(Icons.add_location_alt),
                label: const Text('地図を作る'),
              ),
            ],
          );
        } else {
          final theme = Theme.of(context);
          body = Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                    child: Text('どの地図を編集しますか?', style: theme.textTheme.titleMedium),
                  ),
                  for (final info in store.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Card(
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => setState(() => _chosen = info.name),
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Row(
                              children: [
                                MapThumbnail(png: info.thumbnailPng, size: 64),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(info.name, style: theme.textTheme.titleMedium),
                                      Text(
                                        '${formatMapSize(info)} ・ 家具・場所 ${info.placeCount}件 ・ ルート ${info.routeCount}件',
                                        style: theme.textTheme.bodyMedium?.copyWith(
                                          color: theme.colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(Icons.chevron_right),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: const Text('部屋を編集')),
          body: body,
        );
      },
    );
  }
}

/// What the next tap on the map will put there.
class _AddRequest {
  const _AddRequest(this.kind, [this.type]);

  final pb.PlaceKind kind;
  final FurnitureType? type;

  String get label => switch (kind) {
    pb.PlaceKind.PLACE_FURNITURE => type?.label ?? '家具',
    pb.PlaceKind.PLACE_CHARGER => '充電台',
    pb.PlaceKind.PLACE_NO_GO => '立入禁止の場所',
    _ => '行き先',
  };
}

class _EditorBody extends StatefulWidget {
  const _EditorBody({super.key, required this.mapName});

  final String mapName;

  @override
  State<_EditorBody> createState() => _EditorBodyState();
}

class _EditorBodyState extends State<_EditorBody> {
  final MapViewController _map = MapViewController();
  EditorModel? _modelOrNull;
  RasterNotifier? _raster;
  RobotSession? _session;

  int _tab = 0;
  _AddRequest? _adding;

  EditorModel get _model => _modelOrNull!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_modelOrNull != null) return;
    final services = AppScope.of(context);
    final model = EditorModel(api: services.api, mapName: widget.mapName, messenger: services.messenger);
    _modelOrNull = model;
    _raster = RasterNotifier(model.mapImage, decode: services.decodeMap);
    _session = services.session
      ..places.addListener(_onServerPlaces)
      ..routes.addListener(_onServerRoutes);
    scheduleMicrotask(model.load);
  }

  @override
  void dispose() {
    _session?.places.removeListener(_onServerPlaces);
    _session?.routes.removeListener(_onServerRoutes);
    _raster?.dispose();
    _modelOrNull?.dispose();
    _map.dispose();
    super.dispose();
  }

  void _onServerPlaces() => _model.applyServerPlaces(_session!.places.value);
  void _onServerRoutes() => _model.applyServerRoutes(_session!.routes.value);

  RobotShape get _robotShape => RobotShape.of(_session!.status.value.robot);

  /// A hint for where the robot stops in front of furniture.
  double get _approachClearance => _robotShape.originToFront + 0.12;

  // ---- adding ---------------------------------------------------------------

  Future<void> _requestAdd(pb.PlaceKind kind) async {
    if (kind == pb.PlaceKind.PLACE_CHARGER) {
      final existing = _model.places.where((p) => p.kind == pb.PlaceKind.PLACE_CHARGER).firstOrNull;
      if (existing != null) {
        _model.selectPlace(existing.id);
        _map.reveal(existing.pose.point);
        AppScope.of(context).messenger.info('充電台はすでに置いてあります。動かすときは、そのままドラッグしてください');
        return;
      }
    }
    FurnitureType? type;
    if (kind == pb.PlaceKind.PLACE_FURNITURE) {
      type = await chooseFurnitureType(context);
      if (type == null || !mounted) return;
    }
    _model.selectPlace(null);
    setState(() => _adding = _AddRequest(kind, type));
  }

  pb.Place _draftFor(_AddRequest request, MapPoint at) {
    pb.Pose2D pose(double yaw) => pb.Pose2D(x: at.x, y: at.y, yaw: yaw);
    switch (request.kind) {
      case pb.PlaceKind.PLACE_FURNITURE:
        final type = request.type ?? kFurnitureTypes.last;
        return pb.Place(
          name: _model.freePlaceName(type.label),
          kind: pb.PlaceKind.PLACE_FURNITURE,
          // The front looks down the screen, towards the middle of most rooms.
          pose: pose(-math.pi / 2),
          sizeX: type.depth,
          sizeY: type.width,
          icon: type.key,
        );
      case pb.PlaceKind.PLACE_CHARGER:
        return pb.Place(name: '充電台', kind: pb.PlaceKind.PLACE_CHARGER, pose: pose(math.pi / 2));
      case pb.PlaceKind.PLACE_NO_GO:
        return pb.Place(
          name: _model.freePlaceName('立入禁止'),
          kind: pb.PlaceKind.PLACE_NO_GO,
          pose: pose(0),
          sizeX: 0.6,
          sizeY: 0.6,
        );
      default:
        return pb.Place(name: _model.freePlaceName('行き先'), kind: pb.PlaceKind.PLACE_WAYPOINT, pose: pose(math.pi / 2));
    }
  }

  // ---- map gestures ---------------------------------------------------------

  PlaceHandles? _handles(ViewTransform t) {
    if (_tab != 0 || _adding != null) return null;
    final place = _model.selectedPlace;
    if (place == null) return null;
    return PlaceHandles(place, t, approachClearance: _approachClearance);
  }

  void _onTap(MapHit hit) {
    if (_tab == 0) {
      final add = _adding;
      if (add != null) {
        setState(() => _adding = null);
        unawaited(_model.addPlace(_draftFor(add, hit.map)));
        return;
      }
      // A tap on a handle of the selected place keeps it selected.
      if (_handles(hit.transform)?.hitTest(hit) != null) return;
      _model.selectPlace(hitTestPlace(_model.places, hit)?.id);
      return;
    }
    if (_model.selectedRoute == null) return;
    final place = hitTestPlace(_model.places, hit, where: (p) => p.isDestination);
    if (place != null) unawaited(_model.addStop(place.id));
  }

  MapDrag? _onDragStart(MapHit down) {
    final handles = _handles(down.transform);
    if (handles == null) return null;
    final grabbed = handles.hitTest(down);
    if (grabbed == null) return null;
    final place = handles.place;

    final void Function(MapHit hit) update;
    switch (grabbed.kind) {
      case HandleKind.body:
        final grab = place.pose.point - down.map;
        update = (hit) => setPlacePose(place, place.mapPose.withPosition(hit.map + grab));
      case HandleKind.rotate:
        update = (hit) {
          final yaw = handles.yawForKnobAt(hit.screen);
          if (yaw != null) setPlacePose(place, place.mapPose.withYaw(snapAngle(yaw)));
        };
      case HandleKind.corner:
        update = (hit) {
          final r = resizeRect(
            place.mapPose,
            place.sizeX,
            place.sizeY,
            signX: grabbed.signX,
            signY: grabbed.signY,
            target: hit.map,
            minSize: 0.1,
          );
          place
            ..pose = toPose2D(r.center)
            ..sizeX = r.sizeX
            ..sizeY = r.sizeY;
        };
      case HandleKind.approach:
        update = (hit) {
          // The robot faces the furniture at its stopping spot.
          final yaw = (place.pose.point - hit.map).direction;
          place
            ..hasApproach = true
            ..approachPose = pb.Pose2D(x: hit.map.x, y: hit.map.y, yaw: yaw);
        };
    }

    _model.beginDrag();
    return MapDrag(
      onUpdate: (hit) {
        update(hit);
        _model.touch();
      },
      onEnd: () {
        _model.endDrag();
        unawaited(_model.commitPlace(place));
      },
    );
  }

  // ---- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListenableBuilder(
      listenable: _model,
      builder: (context, _) {
        final model = _model;
        final Widget body;
        if (model.loadError != null) {
          body = CenteredNote(
            icon: Icons.error_outline,
            title: model.loadError!,
            actions: [FilledButton(onPressed: model.load, child: const Text('もう一度読み込む'))],
          );
        } else if (!model.loaded) {
          body = const CenteredNote(busy: true, title: '地図を読み込んでいます…');
        } else {
          body = _buildEditor(context);
        }
        return Scaffold(
          appBar: AppBar(
            title: Text('部屋を編集: ${widget.mapName}', overflow: TextOverflow.ellipsis),
            actions: [
              if (model.loaded)
                Padding(
                  padding: const EdgeInsets.only(right: 12),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        model.saving ? Icons.sync : Icons.cloud_done_outlined,
                        size: 18,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 4),
                      Text(model.saving ? '保存中…' : '自動保存', style: theme.textTheme.bodySmall),
                    ],
                  ),
                ),
            ],
          ),
          body: body,
        );
      },
    );
  }

  Widget _buildEditor(BuildContext context) {
    final model = _model;
    final route = _tab == 1 ? model.selectedRoute : null;
    final adding = _adding;

    String? banner;
    Widget? bannerAction;
    if (_tab == 0 && adding != null) {
      banner = '「${adding.label}」を置く場所を、地図の上で押してください';
      bannerAction = TextButton(onPressed: () => setState(() => _adding = null), child: const Text('やめる'));
    } else if (_tab == 1 && route != null) {
      banner = '地図の家具や行き先を押すと、その順番でルートに入ります';
    }

    return MapAndPanel(
      map: MapWithHint(
        hint: banner == null ? null : MapBanner(text: banner, action: bannerAction),
        map: MapView(
          controller: _map,
          raster: _raster,
          places: model.places,
          selectedPlaceId: _tab == 0 ? model.selectedPlaceId : null,
          routeStops: route == null ? const [] : [for (final s in route.stops) s.placeId],
          repaint: model,
          emptyText: 'この地図には絵がありません',
          overlay: (canvas, size, t, labels) => _handles(t)?.paint(canvas, labels, _robotShape),
          onTap: _onTap,
          onDragStart: _onDragStart,
        ),
      ),
      panel: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 2),
            child: LayoutBuilder(
              builder: (context, constraints) {
                // In a narrow panel the words need the room of the icons.
                final icons = constraints.maxWidth >= 300;
                return SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: [
                    ButtonSegment(value: 0, icon: icons ? const Icon(Icons.chair) : null, label: const Text('家具・場所')),
                    ButtonSegment(value: 1, icon: icons ? const Icon(Icons.route) : null, label: const Text('ルート')),
                  ],
                  selected: {_tab},
                  onSelectionChanged: (s) => setState(() {
                    _tab = s.first;
                    _adding = null;
                  }),
                );
              },
            ),
          ),
          Expanded(
            child: _tab == 0
                ? PlacesPanel(model: model, onAdd: _requestAdd, onShow: (p) => _map.reveal(p.pose.point))
                : RoutesPanel(model: model),
          ),
        ],
      ),
    );
  }
}
