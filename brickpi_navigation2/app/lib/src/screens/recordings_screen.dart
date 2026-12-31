import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../routes.dart';
import '../state/robot_session.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/format.dart';
import '../widgets/recording_actions.dart';

/// The list of recordings: record, delete, and make a map from one.
class RecordingsScreen extends StatefulWidget {
  const RecordingsScreen({super.key});

  @override
  State<RecordingsScreen> createState() => _RecordingsScreenState();
}

class _RecordingsScreenState extends State<RecordingsScreen> with BusyState {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).recordings.refresh();
    });
  }

  Future<void> _delete(pb.RecordingInfo info) async {
    final services = AppScope.of(context);
    final yes = await confirm(
      context,
      title: '録画データを削除しますか?',
      message: '「${info.name}」を削除します。元には戻せません。',
      yes: '削除する',
      danger: true,
    );
    if (!yes) return;
    await runAck(services, () => services.api.deleteRecording(info.name), success: '削除しました');
    await services.recordings.refresh();
  }

  Future<void> _makeMap(pb.RecordingInfo info) async {
    final services = AppScope.of(context);
    final ok = await runAck(services, () => services.api.startMapping(recording: info.name));
    if (ok && mounted) await Navigator.of(context).pushNamed(Routes.mapping);
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    final store = services.recordings;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('録画データ'),
        actions: [
          IconButton(tooltip: '一覧を更新', onPressed: store.refresh, icon: const Icon(Icons.refresh)),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([store, session.status, session.link]),
        builder: (context, _) {
          final status = session.status.value;
          final online = session.link.value == LinkState.online;
          final canMap = online && status.isIdle && status.modeReady;
          final items = store.items;

          // One scrolling page: on a phone that lies on its side the list
          // would otherwise be left with almost no room below the card.
          final Widget list;
          if (!store.loaded && store.error != null) {
            list = _filling(
              CenteredNote(
                icon: Icons.cloud_off,
                title: store.error!,
                actions: [FilledButton(onPressed: store.refresh, child: const Text('もう一度読み込む'))],
              ),
            );
          } else if (!store.loaded) {
            list = _filling(const CenteredNote(busy: true, title: '読み込んでいます…'));
          } else if (items.isEmpty) {
            list = _filling(
              const CenteredNote(
                icon: Icons.video_library_outlined,
                title: '録画データはまだありません',
                text: '上の「録画を始める」を押してから、ロボットを手動で動かして部屋をひと回りしてください。',
              ),
            );
          } else {
            list = SliverPadding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
              sliver: SliverList.separated(
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, i) => _RecordingCard(
                  info: items[i],
                  canMap: canMap && !busy,
                  onMakeMap: () => guard(() => _makeMap(items[i])),
                  onDelete: busy ? null : () => guard(() => _delete(items[i])),
                ),
              ),
            );
          }

          return Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
                      child: _RecordControl(status: status, enabled: online),
                    ),
                  ),
                  if (online && !canMap && items.isNotEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 6),
                        child: Text(
                          '「この録画から地図を作る」は、待機中のときに使えます(いま: ${modeLabel(status)})',
                          style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF8A4B00)),
                        ),
                      ),
                    ),
                  list,
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// A note in the middle of the room that is left below the card.
  static Widget _filling(Widget note) => SliverFillRemaining(hasScrollBody: false, child: note);
}

/// Start / stop of a recording, with a word on what recording is for.
class _RecordControl extends StatelessWidget {
  const _RecordControl({required this.status, required this.enabled});

  final pb.SystemStatus status;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final rec = status.recording;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (rec.active)
              Row(
                children: [
                  const Icon(Icons.fiber_manual_record, color: Color(0xFFD50000), size: 18),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '録画中: ${rec.name}(${formatClock(rec.duration)} ・ ${formatBytes(rec.sizeBytes)})',
                      style: theme.textTheme.titleSmall,
                    ),
                  ),
                ],
              )
            else
              Text(
                '録画すると、ロボットのセンサーのデータが保存されます。録画しながら手動で部屋をひと回りすると、'
                'あとでその録画から地図を作れます。',
                style: theme.textTheme.bodyMedium,
              ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                IgnorePointer(
                  ignoring: !enabled,
                  child: Opacity(opacity: enabled ? 1 : 0.5, child: const RecordingToggle()),
                ),
                TextButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed(Routes.drive),
                  icon: const Icon(Icons.gamepad),
                  label: const Text('手動で動かす'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RecordingCard extends StatelessWidget {
  const _RecordingCard({required this.info, required this.canMap, required this.onMakeMap, required this.onDelete});

  final pb.RecordingInfo info;
  final bool canMap;
  final VoidCallback onMakeMap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  info.active ? Icons.fiber_manual_record : Icons.movie_outlined,
                  color: info.active ? const Color(0xFFD50000) : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(info.name, style: theme.textTheme.titleMedium),
                      const SizedBox(height: 2),
                      Text(
                        // Length and size of the one being recorded grow all
                        // the time; the list would show old numbers.
                        info.active
                            ? '${formatDateTime(info.started)} 開始'
                            : '${formatDateTime(info.started)} ・ 長さ ${formatDurationWords(info.duration)} ・ '
                                  '${formatBytes(info.sizeBytes)}',
                        style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            if (info.active)
              Text('録画中です。止めると使えるようになります', style: theme.textTheme.bodySmall)
            else
              Wrap(
                spacing: 8,
                runSpacing: 4,
                alignment: WrapAlignment.end,
                children: [
                  FilledButton.tonalIcon(
                    onPressed: canMap ? onMakeMap : null,
                    icon: const Icon(Icons.add_location_alt),
                    label: const Text('この録画から地図を作る'),
                  ),
                  TextButton.icon(
                    onPressed: onDelete,
                    icon: const Icon(Icons.delete_outline),
                    label: const Text('削除'),
                    style: TextButton.styleFrom(foregroundColor: scheme.error),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
