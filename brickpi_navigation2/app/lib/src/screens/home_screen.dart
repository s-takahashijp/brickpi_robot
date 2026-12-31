import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../routes.dart';
import '../state/availability.dart';
import '../state/robot_session.dart';
import '../state/shown_map.dart';
import '../widgets/app_frame.dart';
import '../widgets/app_scope.dart';
import '../widgets/breakpoints.dart';
import '../widgets/dialogs.dart';
import '../widgets/format.dart';
import '../widgets/robot_link_panel.dart';

/// The first screen: the state at a glance and the main actions.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  /// The button of the state card that opens the panel "ロボットとの接続".
  static const Key robotLinkKey = ValueKey<String>('home-robot-link');

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with BusyState {
  Future<void> _returnToCharger() async {
    final services = AppScope.of(context);
    final ok = await runAck(services, services.api.returnToCharger, success: '充電台へ戻ります');
    if (ok && mounted) await Navigator.of(context).pushNamed(Routes.navigate);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    return Scaffold(
      appBar: AppBar(automaticallyImplyLeading: false, titleSpacing: 16, title: const Text('brickpi_navigation2')),
      body: ListenableBuilder(
        listenable: Listenable.merge([session.link, session.status, session.places, services.maps]),
        builder: (context, _) {
          final link = session.link.value;
          final status = session.status.value;
          final hasCharger = placesForStatus(
            status,
            session.places.value,
          ).any((p) => p.kind == pb.PlaceKind.PLACE_CHARGER);

          Availability can(HomeAction action) => availabilityOf(
            action,
            link: link,
            status: status,
            mapsLoaded: services.maps.loaded,
            mapCount: services.maps.items.length,
            hasCharger: hasCharger,
          );

          void open(String route) => Navigator.of(context).pushNamed(route);

          final recording = status.recording;
          final tiles = <Widget>[
            _ActionTile(
              icon: Icons.add_location_alt,
              title: '地図を作る',
              text: status.isMapping && link == LinkState.online ? '作成中です。押すと続きを開きます' : 'ロボットを動かして、部屋の地図を作ります',
              availability: can(HomeAction.mapping),
              onTap: () => open(Routes.mapping),
            ),
            _ActionTile(
              icon: Icons.chair,
              title: '部屋を編集',
              text: '家具・行き先・充電台・立入禁止の場所を地図に置きます',
              availability: can(HomeAction.editor),
              onTap: () => open(Routes.editor),
            ),
            _ActionTile(
              icon: Icons.navigation,
              title: '移動する',
              text: status.isNavigation && link == LinkState.online ? '移動モード中です。押すと続きを開きます' : '行き先を選んで、ロボットを自動で移動させます',
              availability: can(HomeAction.navigate),
              onTap: () => open(Routes.navigate),
            ),
            _ActionTile(
              icon: Icons.bolt,
              title: '充電台に戻る',
              text: '充電台まで自動で戻ります',
              availability: busy ? const Availability.no('指示を送っています…') : can(HomeAction.charger),
              onTap: () => guard(_returnToCharger),
            ),
            _ActionTile(
              icon: Icons.gamepad,
              title: '手動で動かす',
              text: 'ジョイスティックでロボットを動かします',
              availability: can(HomeAction.drive),
              onTap: () => open(Routes.drive),
            ),
            _ActionTile(
              icon: Icons.video_library,
              title: '録画データ',
              text: recording.active && link == LinkState.online
                  ? '録画中(${formatClock(recording.duration)})。押すと一覧を開きます'
                  : 'センサーのデータを録画して、あとで地図づくりに使えます',
              availability: can(HomeAction.recordings),
              onTap: () => open(Routes.recordings),
            ),
            _ActionTile(
              icon: Icons.map,
              title: '地図の管理',
              text: services.maps.loaded
                  ? '保存した地図(${services.maps.items.length}件)の切り替え・名前変更・削除'
                  : '保存した地図の切り替え・名前変更・削除',
              availability: can(HomeAction.maps),
              onTap: () => open(Routes.maps),
            ),
          ];

          final card = _StateCard(
            link: link,
            status: status,
            endpoint: _endpointText(services),
            onRobotLink: () => showRobotLinkPanel(context),
          );

          // Windows that are wide or on their side: the state on the left,
          // the actions on the right. Otherwise the actions are below the
          // state. The actions are in two columns where they fit, and either
          // way the whole page scrolls.
          final layout = WindowLayout.of(context);
          if (layout.sideBySide) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: layout.sidePanelWidth, child: card),
                  const SizedBox(width: 16),
                  Expanded(child: _TileGrid(tiles: tiles)),
                ],
              ),
            );
          }
          return SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                card,
                const SizedBox(height: 10),
                _TileGrid(tiles: tiles),
              ],
            ),
          );
        },
      ),
    );
  }

  static String? _endpointText(AppServices services) {
    final config = services.config;
    if (config.demo || !config.endpointOverridden) return null;
    return config.endpoint.toString();
  }
}

/// The tiles, in two columns where there is room. The tiles of a row are
/// equally high, however many lines their texts take.
class _TileGrid extends StatelessWidget {
  const _TileGrid({required this.tiles});

  final List<Widget> tiles;

  /// From this width of the grid on, two tiles are readable side by side.
  static const double _twoColumnsWidth = 560;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        const gap = 10.0;
        final columns = constraints.maxWidth >= _twoColumnsWidth ? 2 : 1;
        return Column(
          children: [
            for (var i = 0; i < tiles.length; i += columns)
              Padding(
                padding: const EdgeInsets.only(bottom: gap),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var c = 0; c < columns; c++) ...[
                        if (c > 0) const SizedBox(width: gap),
                        Expanded(child: i + c < tiles.length ? tiles[i + c] : const SizedBox.shrink()),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Robot, mode, map, position and link quality in plain words.
class _StateCard extends StatelessWidget {
  const _StateCard({required this.link, required this.status, required this.endpoint, required this.onRobotLink});

  final LinkState link;
  final pb.SystemStatus status;

  /// The server's address when it was chosen with `?api=`.
  final String? endpoint;

  /// Opens the panel "ロボットとの接続".
  final VoidCallback onRobotLink;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    const ok = StatusBar.okColor;
    final rows = <Widget>[];

    void row(IconData icon, String label, String value, {Color? color, String? detail}) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, size: 20, color: color ?? scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              SizedBox(
                width: 100,
                child: Text(label, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      value,
                      style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, color: color),
                    ),
                    if (detail != null)
                      Text(detail, style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    // The way to the panel "ロボットとの接続", right below the line about the
    // robot: the main action while the robot does not answer.
    Widget linkButton({required bool primary}) => Padding(
      padding: const EdgeInsets.only(left: 28, top: 2, bottom: 4),
      child: Align(
        alignment: Alignment.centerLeft,
        child: primary
            ? FilledButton.icon(
                key: HomeScreen.robotLinkKey,
                onPressed: onRobotLink,
                icon: const Icon(Icons.link),
                label: const Text('接続する'),
              )
            : OutlinedButton.icon(
                key: HomeScreen.robotLinkKey,
                onPressed: onRobotLink,
                icon: const Icon(Icons.settings_ethernet),
                label: const Text('接続の状態'),
              ),
      ),
    );

    if (link != LinkState.online) {
      row(
        link == LinkState.connecting ? Icons.hourglass_top : Icons.cloud_off,
        'サーバー',
        link == LinkState.connecting ? '接続しています…' : '接続できません',
        color: link == LinkState.connecting ? null : scheme.error,
        detail: link == LinkState.connecting ? null : 'パソコンでサーバーが動いているか、Wi-Fiがつながっているか確認してください',
      );
      rows.add(linkButton(primary: false));
    } else {
      row(
        Icons.smart_toy,
        'ロボット',
        status.robotOnline ? 'オンライン' : '応答なし',
        color: status.robotOnline ? ok : scheme.error,
        detail: status.robotOnline ? null : 'ロボットの電源とWi-Fiを確認してください',
      );
      rows.add(linkButton(primary: !status.robotOnline));
      row(
        Icons.info_outline,
        'いまの状態',
        modeLabel(status),
        detail: status.modeReady ? null : (status.modeDetail.isEmpty ? '切り替え中…' : '切り替え中: ${status.modeDetail}'),
      );
      row(Icons.map_outlined, '使用中の地図', status.activeMap.isEmpty ? 'なし' : status.activeMap);
      if (status.isNavigation) {
        row(
          Icons.my_location,
          '現在地',
          status.localized ? 'わかっています' : 'まだ合っていません',
          color: status.localized ? ok : const Color(0xFFB26A00),
          detail: status.localized ? null : '「移動する」の画面で合わせてください',
        );
      } else {
        row(
          Icons.my_location,
          '現在地',
          status.isMapping ? '地図を作りながら確認中' : '—',
          detail: status.isMapping ? null : '移動モードのときにわかります',
        );
      }
      if (status.robotOnline) {
        final quality = linkQualityOf(status);
        final percent = (status.scanRate / 40 * 100).clamp(0, 100).round();
        // How much later than usual the data arrives; mentioned from the
        // point where it can be felt.
        final delay = status.linkDelay;
        final delayText = !delay.isFinite || delay < 0.3
            ? ''
            : (delay < 10 ? '、遅れ 約${delay.toStringAsFixed(1)}秒' : '、遅れ 10秒以上');
        row(
          switch (quality) {
            LinkQuality.good => Icons.wifi,
            LinkQuality.fair => Icons.wifi_2_bar,
            LinkQuality.poor => Icons.wifi_1_bar,
            LinkQuality.unknown => Icons.wifi_find,
          },
          '通信の状態',
          linkQualityLabel(quality),
          color: switch (quality) {
            LinkQuality.good => ok,
            LinkQuality.fair => const Color(0xFFB26A00),
            LinkQuality.poor => scheme.error,
            LinkQuality.unknown => null,
          },
          detail: quality == LinkQuality.unknown
              ? 'LiDAR のデータが届いていないため、通信の強さを調べられません'
              : '届いているデータ 約$percent%$delayText',
        );
      } else {
        row(Icons.wifi_off, '通信の状態', '—');
      }
    }
    if (endpoint != null) row(Icons.dns_outlined, '接続先', endpoint!);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows),
      ),
    );
  }
}

/// One main action. When it cannot work now it is greyed out and says why.
class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.title,
    required this.text,
    required this.availability,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String text;
  final Availability availability;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final enabled = availability.enabled;
    final titleColor = enabled ? scheme.onSurface : scheme.onSurface.withValues(alpha: 0.5);
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: enabled
            ? scheme.primaryContainer.withValues(alpha: 0.45)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.5),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: enabled ? scheme.primary.withValues(alpha: 0.35) : scheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled ? onTap : null,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: enabled ? scheme.primary : scheme.onSurface.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, color: scheme.onPrimary, size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(title, style: theme.textTheme.titleMedium?.copyWith(fontSize: 17, color: titleColor)),
                        const SizedBox(height: 1),
                        Text(
                          enabled ? text : availability.reason,
                          style: theme.textTheme.bodySmall?.copyWith(
                            fontSize: 12.5,
                            color: enabled ? scheme.onSurfaceVariant : const Color(0xFF8A4B00),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    enabled ? Icons.chevron_right : Icons.lock_outline,
                    color: enabled ? scheme.primary : scheme.onSurface.withValues(alpha: 0.4),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
