import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';
import '../map/place_style.dart';
import '../state/editor_model.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/format.dart';

/// Asks which kind of furniture to place. Null when the user gave up.
Future<FurnitureType?> chooseFurnitureType(BuildContext context) {
  return showDialog<FurnitureType>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return AlertDialog(
        title: const Text('どの家具を置きますか?'),
        contentPadding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        content: SingleChildScrollView(
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final type in kFurnitureTypes)
                Material(
                  color: theme.colorScheme.surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.of(context).pop(type),
                    child: SizedBox(
                      width: 78,
                      height: 72,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(type.icon, size: 30, color: PlaceColors.furnitureBorder),
                          const SizedBox(height: 4),
                          Text(type.label, style: theme.textTheme.bodyMedium),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('やめる'))],
      );
    },
  );
}

String _centimetres(double metres) => '${(metres * 100).round()} cm';

/// First tab of the editor: add places, list them, and change the selected
/// one.
class PlacesPanel extends StatelessWidget {
  const PlacesPanel({super.key, required this.model, required this.onAdd, required this.onShow});

  final EditorModel model;

  /// The user wants to put a new place of this kind on the map.
  final void Function(pb.PlaceKind kind) onAdd;

  /// Bring this place into view.
  final void Function(pb.Place place) onShow;

  @override
  Widget build(BuildContext context) {
    final selected = model.selectedPlace;
    if (selected != null) return _PlaceProperties(model: model, place: selected);

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget add(IconData icon, String label, pb.PlaceKind kind) => OutlinedButton.icon(
      onPressed: () => onAdd(kind),
      icon: Icon(icon, color: PlaceColors.of(kind)),
      label: Text(label),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
      children: [
        const SectionTitle('地図に置く'),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            add(Icons.chair, '家具', pb.PlaceKind.PLACE_FURNITURE),
            add(Icons.place, '行き先', pb.PlaceKind.PLACE_WAYPOINT),
            add(Icons.bolt, '充電台', pb.PlaceKind.PLACE_CHARGER),
            add(Icons.block, '立入禁止', pb.PlaceKind.PLACE_NO_GO),
          ],
        ),
        const SizedBox(height: 8),
        SectionTitle('置いてあるもの(${model.places.length})'),
        if (model.places.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'まだ何もありません。上のボタンを押してから、地図の上で置く場所を押してください。',
              style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
            ),
          ),
        for (final p in model.places)
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            leading: Icon(placeIcon(p), color: PlaceColors.of(p.kind)),
            title: Text(p.name, style: theme.textTheme.titleSmall),
            subtitle: Text(placeKindLabel(p.kind)),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              model.selectPlace(p.id);
              onShow(p);
            },
          ),
      ],
    );
  }
}

/// Name, type and actions of the selected place.
class _PlaceProperties extends StatelessWidget {
  const _PlaceProperties({required this.model, required this.place});

  final EditorModel model;
  final pb.Place place;

  Future<void> _rename(BuildContext context) async {
    final name = await promptText(context, title: '名前を変える', initial: place.name, ok: '変更する');
    if (name == null || name == place.name) return;
    place.name = name;
    model.touch();
    await model.commitPlace(place);
  }

  Future<void> _delete(BuildContext context) async {
    final yes = await confirm(
      context,
      title: '「${place.name}」を削除しますか?',
      message: place.isDestination ? 'ルートに入っている場合は、ルートからも外れます。' : null,
      yes: '削除する',
      danger: true,
    );
    if (yes) await model.deletePlace(place.id);
  }

  void _commit() {
    model.touch();
    unawaited(model.commitPlace(place));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final furniture = place.kind == pb.PlaceKind.PLACE_FURNITURE;

    final String size = place.isRect ? ' ・ 幅 ${_centimetres(place.sizeY)} × 奥行き ${_centimetres(place.sizeX)}' : '';
    final String hint = switch (place.kind) {
      pb.PlaceKind.PLACE_FURNITURE => 'ドラッグで移動、丸いつまみで向き、四すみの四角で大きさを変えられます。太い線の側が正面です。',
      pb.PlaceKind.PLACE_NO_GO => 'ドラッグで移動、丸いつまみで向き、四すみの四角で大きさを変えられます。ロボットはこの中に入りません。',
      pb.PlaceKind.PLACE_CHARGER => 'ドラッグで移動できます。丸いつまみで、充電中のロボットの向きを決めます。',
      _ => 'ドラッグで移動できます。丸いつまみで、着いたときのロボットの向きを決めます。',
    };

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 8, 16),
      children: [
        Row(
          children: [
            Icon(placeIcon(place), color: PlaceColors.of(place.kind)),
            const SizedBox(width: 8),
            Expanded(child: Text(place.name, style: theme.textTheme.titleMedium)),
            IconButton(tooltip: '選択をやめる', onPressed: () => model.selectPlace(null), icon: const Icon(Icons.close)),
          ],
        ),
        Text('${placeKindLabel(place.kind)}$size', style: muted),
        const SizedBox(height: 6),
        // What can be done with it comes first: on a phone only the top of
        // this panel is in view.
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [
            OutlinedButton.icon(
              onPressed: () => _rename(context),
              icon: const Icon(Icons.edit),
              label: const Text('名前を変える'),
            ),
            OutlinedButton.icon(
              onPressed: () {
                setPlacePose(place, place.mapPose.withYaw(normalizeAngle(place.pose.yaw + math.pi / 2)));
                _commit();
              },
              icon: const Icon(Icons.rotate_90_degrees_ccw),
              label: const Text('90°回す'),
            ),
            OutlinedButton.icon(
              onPressed: () => _delete(context),
              style: OutlinedButton.styleFrom(foregroundColor: scheme.error),
              icon: const Icon(Icons.delete_outline),
              label: const Text('削除'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(hint, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
        if (furniture) ...[
          const SizedBox(height: 8),
          const SectionTitle('家具の種類'),
          Wrap(
            spacing: 6,
            runSpacing: 2,
            children: [
              for (final type in kFurnitureTypes)
                ChoiceChip(
                  avatar: Icon(type.icon, size: 18),
                  showCheckmark: false,
                  label: Text(type.label),
                  selected: furnitureTypeOf(place.icon).key == type.key,
                  onSelected: (_) {
                    place.icon = type.key;
                    _commit();
                  },
                ),
            ],
          ),
          const SizedBox(height: 8),
          const SectionTitle('ロボットが止まる位置'),
          Text(
            place.hasApproach ? '自分で決めた位置です。緑のロボットをドラッグすると変えられます。' : '標準(正面の少し手前)です。緑のロボットをドラッグすると、自分で決められます。',
            style: muted,
          ),
          if (place.hasApproach)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () {
                  place
                    ..hasApproach = false
                    ..clearApproachPose();
                  _commit();
                },
                icon: const Icon(Icons.restart_alt),
                label: const Text('標準の位置に戻す'),
              ),
            ),
        ],
      ],
    );
  }
}

/// Second tab of the editor: the routes of the map, and the stops of the one
/// being edited.
class RoutesPanel extends StatelessWidget {
  const RoutesPanel({super.key, required this.model});

  final EditorModel model;

  Future<void> _create(BuildContext context) async {
    final name = await promptText(
      context,
      title: '新しいルート',
      message: 'ルートの名前を入力してください。',
      initial: model.freeRouteName('ルート'),
      ok: '作る',
    );
    if (name != null) model.startRoute(name);
  }

  Future<void> _rename(BuildContext context, pb.Route route) async {
    final name = await promptText(context, title: 'ルートの名前を変える', initial: route.name, ok: '変更する');
    if (name == null || name == route.name) return;
    await model.renameRoute(name);
  }

  Future<void> _delete(BuildContext context, pb.Route route) async {
    final yes = await confirm(context, title: 'ルート「${route.name}」を削除しますか?', yes: '削除する', danger: true);
    if (yes) await model.deleteSelectedRoute();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    final route = model.selectedRoute;

    if (route == null) {
      return ListView(
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
        children: [
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: () => _create(context),
              icon: const Icon(Icons.add),
              label: const Text('新しいルートを作る'),
            ),
          ),
          const SizedBox(height: 8),
          SectionTitle('ルート(${model.routes.length})'),
          if (model.routes.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('ルートはまだありません。ルートを作ると、決めた順番で場所をまわらせることができます。', style: muted),
            ),
          for (final r in model.routes)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: const Icon(Icons.route, color: PlaceColors.route),
              title: Text(r.name, style: theme.textTheme.titleSmall),
              subtitle: Text('${r.stops.length}か所'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => model.selectRoute(r.id),
            ),
        ],
      );
    }

    final stops = route.stops;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 2, right: 6),
          child: Row(
            children: [
              IconButton(
                tooltip: 'ルートの一覧へ',
                onPressed: () => model.selectRoute(null),
                icon: const Icon(Icons.arrow_back),
              ),
              Expanded(
                child: Text(route.name, style: theme.textTheme.titleMedium, overflow: TextOverflow.ellipsis),
              ),
              IconButton(tooltip: '名前を変える', onPressed: () => _rename(context, route), icon: const Icon(Icons.edit)),
              IconButton(
                tooltip: 'このルートを削除',
                onPressed: () => _delete(context, route),
                icon: Icon(Icons.delete_outline, color: scheme.error),
              ),
            ],
          ),
        ),
        if (route.id.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text('行き先を1つ入れると保存されます', style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF8A4B00))),
          ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 0, 4, 16),
            children: [
              if (stops.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 8, 8, 8),
                  child: Text('地図の上で、まわりたい家具や行き先を順番に押してください。', style: muted),
                ),
              for (var i = 0; i < stops.length; i++)
                _StopTile(
                  key: ValueKey('stop-$i-${stops[i].placeId}'),
                  model: model,
                  index: i,
                  count: stops.length,
                  stop: stops[i],
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _StopTile extends StatelessWidget {
  const _StopTile({super.key, required this.model, required this.index, required this.count, required this.stop});

  final EditorModel model;
  final int index;
  final int count;
  final pb.RouteStop stop;

  static const List<double> _waits = [0, 2, 5, 10, 30, 60];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final place = model.placeById(stop.placeId);
    return ListTile(
      contentPadding: const EdgeInsets.only(left: 4),
      horizontalTitleGap: 10,
      leading: Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: const BoxDecoration(color: PlaceColors.route, shape: BoxShape.circle),
        child: Text(
          '${index + 1}',
          style: const TextStyle(color: Color(0xFFFFFFFF), fontWeight: FontWeight.w700, fontSize: 14),
        ),
      ),
      title: Text(place?.name ?? '(なくなった場所)', style: theme.textTheme.titleSmall),
      subtitle: Text(stop.wait > 0 ? '着いたら${formatDurationWords(stop.wait)}待つ' : '待たずに次へ'),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: '順番を前へ',
            onPressed: index > 0 ? () => model.moveStop(index, -1) : null,
            icon: const Icon(Icons.arrow_upward),
          ),
          IconButton(
            tooltip: '順番を後ろへ',
            onPressed: index < count - 1 ? () => model.moveStop(index, 1) : null,
            icon: const Icon(Icons.arrow_downward),
          ),
          PopupMenuButton<double>(
            tooltip: '待ち時間・ルートから外す',
            onSelected: (v) {
              if (v < 0) {
                unawaited(model.removeStop(index));
              } else {
                unawaited(model.setWait(index, v));
              }
            },
            itemBuilder: (context) => [
              for (final w in _waits)
                PopupMenuItem(value: w, child: Text(w == 0 ? '待たずに次へ' : '着いたら${formatDurationWords(w)}待つ')),
              const PopupMenuDivider(),
              const PopupMenuItem(value: -1, child: Text('ルートから外す')),
            ],
          ),
        ],
      ),
    );
  }
}
