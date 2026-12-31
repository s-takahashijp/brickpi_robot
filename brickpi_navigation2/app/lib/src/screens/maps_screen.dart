import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../routes.dart';
import '../state/availability.dart';
import '../widgets/app_scope.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/format.dart';

/// The saved maps: use one, edit its room, clean up its picture, rename,
/// delete.
class MapsScreen extends StatefulWidget {
  const MapsScreen({super.key});

  @override
  State<MapsScreen> createState() => _MapsScreenState();
}

class _MapsScreenState extends State<MapsScreen> with BusyState {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).maps.refresh();
    });
  }

  Future<void> _use(pb.MapInfo info, {required bool active}) async {
    final services = AppScope.of(context);
    if (!active) {
      final ok = await runAck(services, () => services.api.startNavigation(info.name));
      if (!ok) return;
    }
    if (mounted) await Navigator.of(context).pushNamed(Routes.navigate);
  }

  Future<void> _rename(pb.MapInfo info) async {
    final services = AppScope.of(context);
    final name = await promptText(context, title: '地図の名前を変える', initial: info.name, ok: '変更する');
    if (name == null || name == info.name) return;
    await runAck(services, () => services.api.renameMap(info.name, name), success: '名前を変更しました');
    await services.maps.refresh();
  }

  Future<void> _delete(pb.MapInfo info) async {
    final services = AppScope.of(context);
    final yes = await confirm(
      context,
      title: '地図を削除しますか?',
      message: '「${info.name}」と、その地図に置いた家具・行き先・ルートをすべて削除します。元には戻せません。',
      yes: '削除する',
      danger: true,
    );
    if (!yes) return;
    await runAck(services, () => services.api.deleteMap(info.name), success: '削除しました');
    await services.maps.refresh();
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    final store = services.maps;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('地図の管理'),
        actions: [
          IconButton(tooltip: '一覧を更新', onPressed: store.refresh, icon: const Icon(Icons.refresh)),
          const SizedBox(width: 4),
        ],
      ),
      body: ListenableBuilder(
        listenable: Listenable.merge([store, session.status, session.link]),
        builder: (context, _) {
          final status = session.status.value;
          final canNavigate = availabilityOf(
            HomeAction.navigate,
            link: session.link.value,
            status: status,
            mapsLoaded: store.loaded,
            mapCount: store.items.length,
            hasCharger: false,
          );
          final items = store.items;

          if (!store.loaded && store.error != null) {
            return CenteredNote(
              icon: Icons.cloud_off,
              title: store.error!,
              actions: [FilledButton(onPressed: store.refresh, child: const Text('もう一度読み込む'))],
            );
          }
          if (!store.loaded) return const CenteredNote(busy: true, title: '読み込んでいます…');
          if (items.isEmpty) {
            return CenteredNote(
              icon: Icons.map_outlined,
              title: '地図はまだありません',
              text: '「地図を作る」で、最初の地図を作りましょう。',
              actions: [
                FilledButton.icon(
                  onPressed: () => Navigator.of(context).pushNamed(Routes.mapping),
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
                  if (!canNavigate.enabled)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
                      child: Text(
                        '「使う」はいま使えません: ${canNavigate.reason}',
                        style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF8A4B00)),
                      ),
                    ),
                  for (final info in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _MapCard(
                        info: info,
                        active: status.isNavigation && status.activeMap == info.name,
                        canUse: canNavigate.enabled && !busy,
                        busy: busy,
                        onUse: (active) => guard(() => _use(info, active: active)),
                        onEdit: () => Navigator.of(context).pushNamed(Routes.editorFor(info.name)),
                        onCleanup: () => Navigator.of(context).pushNamed(Routes.cleanupFor(info.name)),
                        onRename: () => guard(() => _rename(info)),
                        onDelete: () => guard(() => _delete(info)),
                      ),
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MapCard extends StatelessWidget {
  const _MapCard({
    required this.info,
    required this.active,
    required this.canUse,
    required this.busy,
    required this.onUse,
    required this.onEdit,
    required this.onCleanup,
    required this.onRename,
    required this.onDelete,
  });

  final pb.MapInfo info;

  /// This map is the one in use for navigation.
  final bool active;
  final bool canUse;
  final bool busy;
  final void Function(bool active) onUse;
  final VoidCallback onEdit;
  final VoidCallback onCleanup;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                MapThumbnail(png: info.thumbnailPng, size: 76),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: Text(info.name, style: theme.textTheme.titleMedium)),
                          if (active) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(color: scheme.primary, borderRadius: BorderRadius.circular(10)),
                              child: Text(
                                '使用中',
                                style: TextStyle(color: scheme.onPrimary, fontSize: 12, fontWeight: FontWeight.w700),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      // One fact per line: on a phone a longer line would
                      // break in the middle of a size.
                      for (final line in [
                        '${formatDateTime(info.created)} 作成',
                        '広さ ${formatMapSize(info)}',
                        '家具・場所 ${info.placeCount}件 ・ ルート ${info.routeCount}件',
                        if (info.edited) '掃除済み(手で直した地図)',
                      ])
                        Text(line, style: theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant)),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            // Groups of buttons, so that a narrow card breaks between the
            // groups and not in the middle of one.
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FilledButton.icon(
                      onPressed: active ? (busy ? null : () => onUse(true)) : (canUse ? () => onUse(false) : null),
                      icon: const Icon(Icons.navigation),
                      label: Text(active ? '移動画面を開く' : '使う'),
                    ),
                    const SizedBox(width: 6),
                    OutlinedButton.icon(onPressed: onEdit, icon: const Icon(Icons.chair), label: const Text('編集')),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: onCleanup,
                  icon: const Icon(Icons.cleaning_services),
                  label: const Text('地図の掃除'),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextButton.icon(
                      onPressed: busy ? null : onRename,
                      icon: const Icon(Icons.edit),
                      label: const Text('名前を変える'),
                    ),
                    TextButton.icon(
                      onPressed: busy ? null : onDelete,
                      style: TextButton.styleFrom(foregroundColor: scheme.error),
                      icon: const Icon(Icons.delete_outline),
                      label: const Text('削除'),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
