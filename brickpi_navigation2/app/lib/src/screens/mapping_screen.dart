import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import '../map/map_view.dart';
import '../routes.dart';
import '../state/robot_session.dart';
import '../widgets/app_scope.dart';
import '../widgets/breakpoints.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/format.dart';
import '../widgets/joystick.dart';
import '../widgets/recording_actions.dart';

/// Making a map: with the live robot (drive it around and watch the map
/// grow) or from a recording (watch it being replayed), then save it under a
/// name.
///
/// What is shown follows the server's mode, so the screen can be left and
/// opened again, or reloaded, while a map is being made.
class MappingScreen extends StatefulWidget {
  const MappingScreen({super.key});

  @override
  State<MappingScreen> createState() => _MappingScreenState();
}

class _MappingScreenState extends State<MappingScreen> with BusyState {
  final MapViewController _map = MapViewController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).recordings.refresh();
    });
  }

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  Future<void> _start({String recording = ''}) async {
    final services = AppScope.of(context);
    _map.fitAll();
    await runAck(services, () => services.api.startMapping(recording: recording));
  }

  Future<void> _save() async {
    final services = AppScope.of(context);
    final name = await promptText(context, title: '地図を保存', message: 'この地図の名前を入力してください。', hint: '例: わが家 1階', ok: '保存する');
    if (name == null) return;
    // The dialog below says that it worked; a message on top would say it twice.
    final ok = await runAck(services, () => services.api.finishMapping(name), announceSuccess: false);
    if (!ok) return;
    unawaited(services.maps.refresh());
    if (!mounted) {
      services.messenger.success('地図「$name」を保存しました');
      return;
    }
    final edit = await confirm(
      context,
      title: '地図「$name」を保存しました',
      message: '続けて、家具や行き先を地図に置きますか?',
      yes: '部屋を編集する',
      no: 'あとで',
    );
    if (!mounted) return;
    if (edit) {
      await Navigator.of(context).pushReplacementNamed(Routes.editorFor(name));
    } else {
      await Navigator.of(context).maybePop();
    }
  }

  Future<void> _quit() async {
    final services = AppScope.of(context);
    final yes = await confirm(
      context,
      title: '地図づくりをやめますか?',
      message: '作成中の地図は保存されません。',
      yes: '保存せずにやめる',
      no: '続ける',
      danger: true,
    );
    if (!yes) return;
    await runAck(services, services.api.goIdle, success: '地図づくりをやめました');
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    return Scaffold(
      appBar: AppBar(title: const Text('地図を作る')),
      body: ListenableBuilder(
        listenable: Listenable.merge([session.link, session.status]),
        builder: (context, _) {
          final link = session.link.value;
          final status = session.status.value;

          if (link != LinkState.online) {
            return CenteredNote(
              busy: link == LinkState.connecting,
              icon: Icons.cloud_off,
              title: link == LinkState.connecting ? 'サーバーに接続しています…' : 'サーバーに接続できません',
            );
          }
          if (status.isNavigation) {
            return CenteredNote(
              icon: Icons.navigation,
              title: '移動モード中は地図を作れません',
              text: '「移動する」の画面で移動モードを終了してから、もう一度開いてください。',
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(context).pushReplacementNamed(Routes.navigate),
                  child: const Text('「移動する」を開く'),
                ),
              ],
            );
          }
          if (status.isMapping) {
            if (!status.modeReady) {
              return SwitchingNote(
                status: status,
                actions: [OutlinedButton(onPressed: busy ? null : () => guard(_quit), child: const Text('やめる'))],
              );
            }
            return _buildLive(context, status);
          }
          if (!status.modeReady) return SwitchingNote(status: status);
          return _StartPanel(
            status: status,
            busy: busy,
            onStartLive: () => guard(_start),
            onStartRecording: (name) => guard(() => _start(recording: name)),
          );
        },
      ),
    );
  }

  Widget _buildLive(BuildContext context, pb.SystemStatus status) {
    final services = AppScope.of(context);
    final session = services.session;
    final replay = status.mode == pb.Mode.MODE_REPLAY_MAPPING;
    final buttons = <Widget>[
      FilledButton.icon(
        onPressed: busy ? null : () => guard(_save),
        icon: const Icon(Icons.save),
        label: const Text('保存'),
      ),
      OutlinedButton.icon(
        onPressed: busy ? null : () => guard(_quit),
        icon: const Icon(Icons.close),
        label: const Text('やめる'),
      ),
    ];
    final body = MapAndPanel(
      mapFlex: 60,
      panelFlex: 40,
      panelMaxHeight: 230,
      floating: replay ? null : (context, mapArea) => FloatingDriveStick(screen: 'mapping', home: mapArea),
      map: MapWithHint(
        hint: MapBanner(
          icon: replay ? Icons.movie_outlined : Icons.gamepad,
          text: replay ? '録画データを再生して、地図を作っています' : 'ロボットを動かすと、通った場所が地図になります。白いところが床です',
        ),
        map: MapView(
          controller: _map,
          raster: services.liveMap,
          pose: session.pose,
          scan: session.scan,
          status: session.status,
          emptyText: '地図を準備しています…',
        ),
      ),
      panel: replay ? _ReplayPanel(status: status, buttons: buttons) : _LivePanel(buttons: buttons),
    );
    // The keyboard drives while the stick is on screen.
    return KeyboardDrive(enabled: !replay, child: body);
  }
}

/// The two ways to begin.
class _StartPanel extends StatelessWidget {
  const _StartPanel({
    required this.status,
    required this.busy,
    required this.onStartLive,
    required this.onStartRecording,
  });

  final pb.SystemStatus status;
  final bool busy;
  final VoidCallback onStartLive;
  final void Function(String recording) onStartRecording;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodyMedium?.copyWith(color: scheme.onSurfaceVariant);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 760),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('ロボットを動かして作る', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('「はじめる」を押してから、ジョイスティックでロボットを動かして、部屋をゆっくりひと回りします。', style: muted),
                    const SizedBox(height: 10),
                    FilledButton.icon(
                      onPressed: status.robotOnline && !busy ? onStartLive : null,
                      icon: const Icon(Icons.play_arrow),
                      label: const Text('はじめる'),
                    ),
                    if (!status.robotOnline)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text(
                          'ロボットが応答していません。電源とWi-Fiを確認してください',
                          style: theme.textTheme.bodySmall?.copyWith(color: const Color(0xFF8A4B00)),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('録画データから作る', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 4),
                    Text('録画しておいたデータを再生して地図を作ります。ロボットは動きません。', style: muted),
                    const SizedBox(height: 6),
                    ListenableBuilder(
                      listenable: services.recordings,
                      builder: (context, _) {
                        final store = services.recordings;
                        final items = store.items.where((r) => !r.active).toList();
                        if (!store.loaded) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text(store.error ?? '読み込んでいます…', style: muted),
                          );
                        }
                        if (items.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            child: Text('録画データはまだありません。「録画データ」の画面で録画できます。', style: muted),
                          );
                        }
                        return Column(
                          children: [
                            for (final r in items)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Row(
                                  children: [
                                    Icon(Icons.movie_outlined, color: scheme.onSurfaceVariant),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(r.name, style: theme.textTheme.titleSmall),
                                          Text(
                                            '${formatDateTime(r.started)} ・ ${formatDurationWords(r.duration)}',
                                            style: theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.tonal(
                                      onPressed: busy ? null : () => onStartRecording(r.name),
                                      child: const Text('これで作る'),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The two buttons, speed and recording while mapping with the live robot.
/// The joystick lies on the map.
class _LivePanel extends StatelessWidget {
  const _LivePanel({required this.buttons});

  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final layout = WindowLayout.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: buttons[0]),
              const SizedBox(width: 8),
              Expanded(child: buttons[1]),
            ],
          ),
          const SizedBox(height: 4),
          const DriveControls(),
          const SizedBox(height: 4),
          const Center(child: RecordingToggle()),
          // Where a keyboard is likely.
          if (!layout.compact) ...[
            const SizedBox(height: 12),
            Text(
              'キーボードの矢印キー(または W A S D)でも動かせます',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
        ],
      ),
    );
  }
}

/// Progress of the replay and the two buttons.
class _ReplayPanel extends StatelessWidget {
  const _ReplayPanel({required this.status, required this.buttons});

  final pb.SystemStatus status;
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final replay = status.replay;
    final fraction = replay.duration > 0 ? (replay.position / replay.duration).clamp(0.0, 1.0) : 0.0;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('録画データ「${replay.recording}」', style: theme.textTheme.titleMedium),
          const SizedBox(height: 8),
          LinearProgressIndicator(value: replay.finished ? 1 : fraction, minHeight: 8),
          const SizedBox(height: 6),
          Text(
            replay.finished
                ? '再生が終わりました。地図を保存できます'
                : '再生中 ${formatClock(replay.position)} / ${formatClock(replay.duration)}',
            style: theme.textTheme.bodyLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'ロボットは動きません。再生の途中でも保存できます。',
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: buttons[0]),
              const SizedBox(width: 8),
              Expanded(child: buttons[1]),
            ],
          ),
        ],
      ),
    );
  }
}
