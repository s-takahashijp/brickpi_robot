import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../geometry/map_geometry.dart';
import '../map/map_paint.dart';
import '../map/map_view.dart';
import '../map/place_style.dart';
import '../map/pose_picker.dart';
import '../routes.dart';
import '../state/robot_session.dart';
import '../state/shown_map.dart';
import '../widgets/app_scope.dart';
import '../widgets/breakpoints.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/format.dart';
import '../widgets/joystick.dart';

/// What a tap on the map means right now.
enum _Pick {
  /// A tap on a place asks to go there.
  none,

  /// The user is telling where the robot is.
  localize,

  /// The user is choosing a point to go to.
  goal,
}

/// Moving on a saved map: choose the map, tell the robot where it is, then
/// send it to places, along routes, or back to its charger.
///
/// What is shown follows the server's mode, so the screen can be left and
/// opened again, or reloaded, at any time.
class NavigationScreen extends StatefulWidget {
  const NavigationScreen({super.key});

  @override
  State<NavigationScreen> createState() => _NavigationScreenState();
}

class _NavigationScreenState extends State<NavigationScreen> with BusyState {
  final MapViewController _map = MapViewController();
  final PosePicker _picker = PosePicker();

  /// What the user asked for; while the position is unknown the screen is in
  /// [_Pick.localize] anyway.
  _Pick _pick = _Pick.none;
  int _tab = 0;
  bool _loop = false;

  /// `SetInitialPose` was accepted; waiting for the server to say `localized`.
  bool _confirming = false;

  /// Right after `SetInitialPose` a status that still says "localized" may be
  /// an old one; it is not taken as the answer.
  bool _tooEarly = false;
  Timer? _settleTimer;
  Timer? _confirmTimeout;
  RobotSession? _session;

  @override
  void initState() {
    super.initState();
    _picker.onSettled = _keepArrowInReach;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).maps.refresh();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final session = AppScope.of(context).session;
    if (!identical(session, _session)) {
      _session?.status.removeListener(_onStatus);
      _session = session..status.addListener(_onStatus);
    }
  }

  @override
  void dispose() {
    _session?.status.removeListener(_onStatus);
    _stopConfirming();
    _picker.dispose();
    _map.dispose();
    super.dispose();
  }

  void _stopConfirming() {
    _settleTimer?.cancel();
    _confirmTimeout?.cancel();
    _settleTimer = null;
    _confirmTimeout = null;
    _confirming = false;
    _tooEarly = false;
  }

  void _onStatus() {
    final status = _session!.status.value;
    if (!mounted) return;
    if (!status.isNavigation) {
      // The mode ended (here or on another device): forget what was picked.
      if (_pick != _Pick.none || _confirming || _picker.pose != null) {
        setState(() {
          _stopConfirming();
          _pick = _Pick.none;
        });
        _picker.clear();
        _map.undoNudge();
      }
      return;
    }
    if (status.localized && _confirming && !_tooEarly) {
      setState(_stopConfirming);
      if (_pick == _Pick.none) _picker.clear();
    }
  }

  // ---- actions --------------------------------------------------------------

  Future<void> _startNavigation(String mapName) async {
    final services = AppScope.of(context);
    _map.fitAll();
    await runAck(services, () => services.api.startNavigation(mapName));
  }

  Future<void> _leave() async {
    final services = AppScope.of(context);
    final yes = await confirm(context, title: '移動モードを終了しますか?', message: 'ロボットは止まり、待機中に戻ります。', yes: '終了する');
    if (!yes) return;
    final ok = await runAck(services, services.api.goIdle, success: '移動モードを終了しました');
    if (ok && mounted) await Navigator.of(context).maybePop();
  }

  Future<void> _setInitialPose() async {
    final services = AppScope.of(context);
    final pose = _picker.pose;
    if (pose == null) return;
    final ok = await runAck(services, () => services.api.setInitialPose(toPose2D(pose)));
    if (!ok || !mounted) return;
    _map.undoNudge();
    setState(() {
      _stopConfirming();
      _pick = _Pick.none;
      _confirming = true;
      _tooEarly = true;
    });
    _settleTimer = Timer(const Duration(milliseconds: 1500), () {
      _tooEarly = false;
      _onStatus();
    });
    _confirmTimeout = Timer(const Duration(seconds: 12), () {
      if (!mounted || !_confirming) return;
      setState(_stopConfirming);
      if (!services.session.status.value.localized) {
        services.messenger.warning('現在地を確認できませんでした。場所と向きを見直して、もう一度お試しください');
      }
    });
  }

  void _relocalize() {
    final pose = _session!.pose.value;
    if (pose.valid) {
      _picker.set(pose.pose.mapPose, headingTouched: true);
    } else {
      _picker.clear();
    }
    setState(() => _pick = _Pick.localize);
    _keepArrowInReachAfterLayout();
  }

  void _pickGoal([MapHit? at]) {
    if (at == null) {
      _picker.clear();
    } else {
      _picker.set(MapPose(at.map.x, at.map.y, PosePicker.defaultYaw));
    }
    setState(() => _pick = _Pick.goal);
    _keepArrowInReachAfterLayout();
  }

  /// The knob of the arrow is drawn a fixed distance from the chosen point.
  /// Near the edge of the view it would be off the screen, so the map moves
  /// over just enough to keep it within reach. When the choosing is over the
  /// map goes back to what it showed before (`undoNudge`).
  void _keepArrowInReach() {
    final knob = _picker.knobPosition(_map.transform);
    if (knob != null) _map.nudgeIntoView(knob, margin: PosePicker.knobReach);
  }

  /// The same once the screen has been laid out again: the hint above the
  /// map and the other panel change the size of the map view.
  void _keepArrowInReachAfterLayout() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keepArrowInReach();
    });
  }

  void _cancelPick() {
    _picker.clear();
    _map.undoNudge();
    setState(() => _pick = _Pick.none);
  }

  Future<void> _goToPicked() async {
    final services = AppScope.of(context);
    final pose = _picker.pose;
    if (pose == null) return;
    final ok = await runAck(
      services,
      () => services.api.goToPose(toPose2D(pose), ignoreYaw: !_picker.headingTouched),
      success: '移動を始めます',
    );
    if (ok && mounted) _cancelPick();
  }

  Future<void> _goToPlace(pb.Place place) async {
    final services = AppScope.of(context);
    final charger = place.kind == pb.PlaceKind.PLACE_CHARGER;
    final yes = await confirm(
      context,
      title: charger ? '充電台に戻りますか?' : '「${place.name}」へ移動しますか?',
      yes: charger ? '戻る' : '移動する',
    );
    if (!yes) return;
    await runAck(services, () => services.api.goToPlace(place.id), success: '移動を始めます');
  }

  Future<void> _returnToCharger() async {
    final services = AppScope.of(context);
    await runAck(services, services.api.returnToCharger, success: '充電台へ戻ります');
  }

  Future<void> _followRoute(pb.Route route) async {
    final services = AppScope.of(context);
    await runAck(
      services,
      () => services.api.followRoute(route.id, loop: _loop),
      success: _loop ? 'ルート「${route.name}」をくり返します' : 'ルート「${route.name}」を始めます',
    );
  }

  Future<void> _cancelNavigation() async {
    final services = AppScope.of(context);
    await runAck(services, services.api.cancelNavigation);
  }

  // ---- build ----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    return ListenableBuilder(
      listenable: Listenable.merge([
        session.link,
        session.status,
        session.places,
        session.routes,
        session.nav,
        services.maps,
      ]),
      builder: (context, _) {
        final link = session.link.value;
        final status = session.status.value;
        final inNavigation = link == LinkState.online && status.isNavigation;
        // Things that are needed now and then. They have their words next to
        // them where there is room, and sit in a menu on a phone.
        final extras = <(IconData, String, VoidCallback)>[
          if (inNavigation && status.modeReady) ...[
            if (status.localized && _pick == _Pick.none) (Icons.my_location, '現在地を合わせ直す', _relocalize),
            (Icons.chair, '部屋を編集', () => Navigator.of(context).pushNamed(Routes.editorFor(status.activeMap))),
          ],
        ];
        final wide = WindowLayout.of(context).labelledActions;
        return Scaffold(
          appBar: AppBar(
            title: const Text('移動する'),
            actions: [
              if (wide)
                for (final (icon, label, action) in extras)
                  TextButton.icon(onPressed: action, icon: Icon(icon), label: Text(label)),
              if (inNavigation)
                TextButton.icon(
                  onPressed: busy ? null : () => guard(_leave),
                  icon: const Icon(Icons.logout),
                  label: const Text('終了'),
                ),
              if (!wide && extras.isNotEmpty)
                PopupMenuButton<VoidCallback>(
                  tooltip: 'その他',
                  onSelected: (action) => action(),
                  itemBuilder: (context) => [
                    for (final (icon, label, action) in extras)
                      PopupMenuItem(
                        value: action,
                        child: Row(children: [Icon(icon), const SizedBox(width: 12), Text(label)]),
                      ),
                  ],
                ),
              const SizedBox(width: 4),
            ],
          ),
          body: _body(context, link, status),
        );
      },
    );
  }

  Widget _body(BuildContext context, LinkState link, pb.SystemStatus status) {
    final services = AppScope.of(context);
    if (link != LinkState.online) {
      return CenteredNote(
        busy: link == LinkState.connecting,
        icon: Icons.cloud_off,
        title: link == LinkState.connecting ? 'サーバーに接続しています…' : 'サーバーに接続できません',
      );
    }
    if (status.isMapping) {
      return CenteredNote(
        icon: Icons.add_location_alt,
        title: '地図を作成中は移動できません',
        text: '「地図を作る」の画面で、地図を保存するか、やめてから開いてください。',
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.mapping),
            child: const Text('「地図を作る」を開く'),
          ),
        ],
      );
    }
    if (!status.isNavigation) {
      if (!status.modeReady) return SwitchingNote(status: status);
      return _MapChooser(status: status, busy: busy, onChoose: (name) => guard(() => _startNavigation(name)));
    }
    if (!status.modeReady) {
      return SwitchingNote(
        status: status,
        actions: [OutlinedButton(onPressed: busy ? null : () => guard(_leave), child: const Text('やめる'))],
      );
    }

    final session = services.session;
    final places = placesForStatus(status, session.places.value);
    final routes = routesForStatus(status, session.routes.value);
    final nav = session.nav.value;
    // While the server has not said "localized" the user is asked where the
    // robot is, whatever else was going on.
    final pick = status.localized ? _pick : _Pick.localize;
    final confirming = _confirming && !status.localized;
    final shape = RobotShape.of(status.robot);

    final Widget panel = switch (pick) {
      _Pick.localize => _LocalizePanel(
        picker: _picker,
        confirming: confirming,
        busy: busy,
        canCancel: status.localized,
        onConfirm: () => guard(_setInitialPose),
        onCancel: _cancelPick,
      ),
      _Pick.goal => _GoalPanel(picker: _picker, busy: busy, onConfirm: () => guard(_goToPicked), onCancel: _cancelPick),
      _Pick.none => _NavPanel(
        status: status,
        nav: nav,
        places: places,
        routes: routes,
        tab: _tab,
        loop: _loop,
        busy: busy,
        onTab: (i) => setState(() => _tab = i),
        onLoop: (v) => setState(() => _loop = v),
        onPlace: (p) => guard(() => _goToPlace(p)),
        onCharger: () => guard(_returnToCharger),
        onPickGoal: _pickGoal,
        onRoute: (r) => guard(() => _followRoute(r)),
        onCancel: () => guard(_cancelNavigation),
      ),
    };

    // The stick is on screen while the tab for driving by hand is open.
    final manual = pick == _Pick.none && _tab == 2;
    final body = MapAndPanel(
      // What is picked on the map is confirmed in the panel.
      revealOn: pick,
      floating: manual ? (context, mapArea) => FloatingDriveStick(screen: 'navigate', home: mapArea) : null,
      map: MapWithHint(
        hint: pick == _Pick.none
            ? null
            : MapBanner(text: pick == _Pick.localize ? '地図を押して、ロボットがいる場所を教えてください' : '行きたい場所を地図の上で押してください'),
        map: MapView(
          controller: _map,
          raster: services.liveMap,
          pose: session.pose,
          scan: session.scan,
          nav: session.nav,
          status: session.status,
          places: places,
          highlightedPlaceId: nav.isActive && nav.targetPlaceId.isNotEmpty ? nav.targetPlaceId : null,
          emptyText: '地図を読み込んでいます…',
          repaint: _picker,
          overlay: pick == _Pick.none ? null : (canvas, size, t, labels) => _picker.paint(canvas, t, shape),
          onTap: (hit) {
            if (pick != _Pick.none) {
              if (!confirming) _picker.onTap(hit);
              return;
            }
            final place = hitTestPlace(places, hit, where: (p) => p.isDestination);
            if (place != null && !busy) unawaited(guard(() => _goToPlace(place)));
          },
          onLongPress: pick == _Pick.none ? _pickGoal : null,
          onDragStart: pick != _Pick.none && !confirming ? _picker.onDragStart : null,
        ),
      ),
      panel: panel,
    );
    // The keyboard drives while the stick is on screen.
    return KeyboardDrive(enabled: manual, child: body);
  }
}

/// Lists the saved maps; choosing one starts navigation on it.
class _MapChooser extends StatelessWidget {
  const _MapChooser({required this.status, required this.busy, required this.onChoose});

  final pb.SystemStatus status;
  final bool busy;
  final void Function(String mapName) onChoose;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final store = services.maps;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    if (!store.loaded) {
      if (store.error != null) {
        return CenteredNote(
          icon: Icons.cloud_off,
          title: store.error!,
          actions: [FilledButton(onPressed: store.refresh, child: const Text('もう一度読み込む'))],
        );
      }
      return const CenteredNote(busy: true, title: '地図の一覧を読み込んでいます…');
    }
    if (store.items.isEmpty) {
      return CenteredNote(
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
    }
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
              child: Text('どの地図で移動しますか?', style: theme.textTheme.titleMedium),
            ),
            if (!status.robotOnline)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                child: Text(
                  'ロボットが応答していません。電源とWi-Fiを確認してください',
                  style: theme.textTheme.bodyMedium?.copyWith(color: const Color(0xFF8A4B00)),
                ),
              ),
            for (final info in store.items)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            MapThumbnail(png: info.thumbnailPng, size: 64),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(info.name, style: theme.textTheme.titleMedium),
                                  Text(
                                    '${formatMapSize(info)} ・ 家具・場所 ${info.placeCount}件',
                                    style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: status.robotOnline && !busy ? () => onChoose(info.name) : null,
                          icon: const Icon(Icons.navigation),
                          label: const Text('この地図で移動する'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// The guide for telling the robot where it is.
class _LocalizePanel extends StatelessWidget {
  const _LocalizePanel({
    required this.picker,
    required this.confirming,
    required this.busy,
    required this.canCancel,
    required this.onConfirm,
    required this.onCancel,
  });

  final PosePicker picker;
  final bool confirming;
  final bool busy;

  /// The position is known already (the user only wants to correct it).
  final bool canCancel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.my_location, color: scheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('現在地を合わせる', style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'ロボットが地図のどこにいるかを教えてください。\n'
            '1. 地図の上で、ロボットがいる場所を押す\n'
            '2. 矢印の先の丸を引っぱって、ロボットの向きに合わせる\n'
            '3.「ここに合わせる」を押す',
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 10),
          if (confirming)
            Row(
              children: [
                const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.5)),
                const SizedBox(width: 10),
                Expanded(child: Text('現在地を確認しています…', style: theme.textTheme.bodyLarge)),
              ],
            )
          else
            ListenableBuilder(
              listenable: picker,
              builder: (context, _) => Row(
                children: [
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: picker.pose != null && !busy ? onConfirm : null,
                      icon: const Icon(Icons.check),
                      label: const Text('ここに合わせる'),
                    ),
                  ),
                  if (canCancel) ...[
                    const SizedBox(width: 8),
                    OutlinedButton(onPressed: onCancel, child: const Text('やめる')),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// The guide for choosing a point on the map to go to.
class _GoalPanel extends StatelessWidget {
  const _GoalPanel({required this.picker, required this.busy, required this.onConfirm, required this.onCancel});

  final PosePicker picker;
  final bool busy;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(Icons.place, color: theme.colorScheme.primary),
              const SizedBox(width: 8),
              Expanded(child: Text('地図上の点へ移動', style: theme.textTheme.titleMedium)),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            '行きたい場所を地図の上で押してください。\n'
            '矢印の先の丸を引っぱると、着いたときの向きも決められます(決めなくても移動できます)。',
            style: theme.textTheme.bodyMedium?.copyWith(height: 1.5),
          ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: picker,
            builder: (context, _) => Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: picker.pose != null && !busy ? onConfirm : null,
                    icon: const Icon(Icons.navigation),
                    label: const Text('ここへ移動する'),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(onPressed: onCancel, child: const Text('やめる')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Status of the current move plus the three tabs: places, routes, manual.
class _NavPanel extends StatelessWidget {
  const _NavPanel({
    required this.status,
    required this.nav,
    required this.places,
    required this.routes,
    required this.tab,
    required this.loop,
    required this.busy,
    required this.onTab,
    required this.onLoop,
    required this.onPlace,
    required this.onCharger,
    required this.onPickGoal,
    required this.onRoute,
    required this.onCancel,
  });

  final pb.SystemStatus status;
  final pb.NavStatus nav;
  final List<pb.Place> places;
  final List<pb.Route> routes;
  final int tab;
  final bool loop;
  final bool busy;
  final ValueChanged<int> onTab;
  final ValueChanged<bool> onLoop;
  final void Function(pb.Place place) onPlace;
  final VoidCallback onCharger;
  final VoidCallback onPickGoal;
  final void Function(pb.Route route) onRoute;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final destinations = places
        .where((p) => p.kind == pb.PlaceKind.PLACE_WAYPOINT || p.kind == pb.PlaceKind.PLACE_FURNITURE)
        .toList();
    final hasCharger = places.any((p) => p.kind == pb.PlaceKind.PLACE_CHARGER);
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);

    List<Widget> content;
    switch (tab) {
      case 1:
        content = [
          SwitchListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 4),
            title: const Text('くり返す'),
            subtitle: const Text('最後まで行ったら、最初からもう一度まわります'),
            value: loop,
            onChanged: onLoop,
          ),
          if (routes.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('ルートはまだありません。「部屋を編集」の「ルート」で作れます。', style: muted),
            ),
          for (final r in routes)
            ListTile(
              contentPadding: const EdgeInsets.only(left: 4),
              leading: const Icon(Icons.route, color: PlaceColors.route),
              title: Text(r.name, style: theme.textTheme.titleSmall),
              subtitle: Text('${r.stops.length}か所をまわる'),
              trailing: FilledButton.tonalIcon(
                onPressed: busy || r.stops.isEmpty ? null : () => onRoute(r),
                icon: const Icon(Icons.play_arrow),
                label: const Text('スタート'),
              ),
            ),
        ];
      case 2:
        content = const []; // set below
      default:
        content = [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                FilledButton.icon(
                  onPressed: hasCharger && !busy ? onCharger : null,
                  icon: const Icon(Icons.bolt),
                  label: const Text('充電台に戻る'),
                ),
                OutlinedButton.icon(
                  onPressed: busy ? null : onPickGoal,
                  icon: const Icon(Icons.touch_app),
                  label: const Text('地図上の点へ'),
                ),
              ],
            ),
          ),
          if (!hasCharger)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text('この地図には充電台がありません。「部屋を編集」で置けます。', style: theme.textTheme.bodySmall),
            ),
          if (destinations.isEmpty)
            Padding(
              padding: const EdgeInsets.all(8),
              child: Text('行き先はまだありません。「部屋を編集」で、家具や行き先を置いてください。', style: muted),
            ),
          for (final p in destinations)
            ListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: 4),
              leading: Icon(placeIcon(p), color: PlaceColors.of(p.kind)),
              title: Text(p.name, style: theme.textTheme.titleSmall),
              subtitle: Text(placeKindLabel(p.kind)),
              trailing: const Icon(Icons.chevron_right),
              onTap: busy ? null : () => onPlace(p),
            ),
        ];
    }

    final card = _NavStatusCard(nav: nav, busy: busy, onCancel: onCancel);
    final tabs = Padding(
      padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
      child: SegmentedButton<int>(
        showSelectedIcon: false,
        segments: const [
          ButtonSegment(value: 0, label: Text('行き先')),
          ButtonSegment(value: 1, label: Text('ルート')),
          ButtonSegment(value: 2, label: Text('手動')),
        ],
        selected: {tab},
        onSelectionChanged: (s) => onTab(s.first),
      ),
    );
    if (tab == 2) content = const [_ManualTab()];

    return LayoutBuilder(
      builder: (context, constraints) {
        // In a low panel (a phone on its side) everything scrolls together;
        // otherwise the status and the tabs stay in place above the list.
        if (constraints.maxHeight < 360) {
          return SingleChildScrollView(
            padding: const EdgeInsets.only(bottom: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                card,
                tabs,
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: content),
                ),
              ],
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            card,
            tabs,
            Expanded(
              child: ListView(padding: const EdgeInsets.fromLTRB(10, 0, 10, 12), children: content),
            ),
          ],
        );
      },
    );
  }
}

/// Speed and a word of warning for driving by hand inside the navigation
/// screen. The joystick lies on the map.
class _ManualTab extends StatelessWidget {
  const _ManualTab();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 4),
        const DriveControls(),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            '地図の上のジョイスティックで動かします。手動で動かすと、自動の移動は中止されます。',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ),
      ],
    );
  }
}

/// What the robot is doing on its own right now, with the cancel button.
class _NavStatusCard extends StatelessWidget {
  const _NavStatusCard({required this.nav, required this.busy, required this.onCancel});

  final pb.NavStatus nav;
  final bool busy;
  final VoidCallback onCancel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final task = nav.task.isEmpty ? '移動' : nav.task;

    final IconData icon;
    final Color color;
    final String title;
    String detail = '';
    switch (nav.state) {
      case pb.NavState.NAV_MOVING:
        icon = Icons.navigation;
        color = scheme.primary;
        title = task;
        final parts = <String>['残り ${formatDistance(nav.distanceRemaining)}'];
        if (nav.waypointCount > 0) {
          parts.add('${math.min(nav.waypointIndex + 1, nav.waypointCount)} / ${nav.waypointCount} か所目');
        }
        detail = parts.join(' ・ ');
      case pb.NavState.NAV_WAITING:
        icon = Icons.hourglass_top;
        color = scheme.primary;
        title = task;
        detail = nav.waypointCount > 0
            ? '${math.min(nav.waypointIndex + 1, nav.waypointCount)} / ${nav.waypointCount} か所目に着きました。少し待っています'
            : '着きました。少し待っています';
      case pb.NavState.NAV_SUCCEEDED:
        icon = Icons.check_circle;
        color = const Color(0xFF2E7D32);
        title = '到着しました';
        detail = task;
      case pb.NavState.NAV_FAILED:
        icon = Icons.error;
        color = scheme.error;
        title = '移動できませんでした';
        detail = nav.message.isEmpty ? task : '$task: ${nav.message}';
      case pb.NavState.NAV_CANCELED:
        icon = Icons.cancel;
        color = scheme.onSurfaceVariant;
        title = '中止しました';
        detail = task;
      default:
        icon = Icons.touch_app;
        color = scheme.onSurfaceVariant;
        title = '行き先を選んでください';
        detail = '地図の家具や行き先を押しても選べます';
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.09),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: theme.textTheme.titleSmall?.copyWith(fontSize: 15)),
                if (detail.isNotEmpty)
                  Text(
                    detail,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: nav.state == pb.NavState.NAV_FAILED ? scheme.error : scheme.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          if (nav.isActive) ...[
            const SizedBox(width: 8),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: scheme.error, foregroundColor: scheme.onError),
              onPressed: busy ? null : onCancel,
              icon: const Icon(Icons.stop),
              label: const Text('中止'),
            ),
          ],
        ],
      ),
    );
  }
}
