import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/robot_api.dart';
import '../generated/nav.pb.dart' as pb;
import '../state/messenger.dart';
import '../state/robot_session.dart';
import 'app_scope.dart';
import 'breakpoints.dart';
import 'format.dart';
import 'robot_link_panel.dart';

/// What surrounds every screen: the status of the connection and the robot,
/// the emergency stop, the "cannot connect" banner and short messages.
///
/// It lives outside the navigator, so it stays in place (and the emergency
/// stop stays usable) while screens change and while a dialog is open.
class AppFrame extends StatelessWidget {
  const AppFrame({super.key, required this.child});

  final Widget child;

  /// Height of the title bar of a screen where height is short.
  static const double shortToolbarHeight = 48;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final theme = Theme.of(context);
    // On a phone that lies on its side the bars are lower, so that more is
    // left for the screen itself.
    final short = WindowLayout.of(context).short;
    return Material(
      color: theme.colorScheme.surface,
      // Notches and system bars on every side are left free.
      child: SafeArea(
        child: Column(
          children: [
            if (services.config.demo) const _DemoRibbon(),
            const StatusBar(),
            const WarningStrip(),
            const _OfflineBanner(),
            Expanded(
              child: Stack(
                children: [
                  Positioned.fill(
                    // The screens get a semantic container of their own. A
                    // route (and every dialog) hides from screen readers
                    // what was painted before it in its container; without
                    // this boundary that would be the status bar, the
                    // warnings and the emergency stop.
                    child: Semantics(
                      container: true,
                      explicitChildNodes: true,
                      child: MediaQuery.removePadding(
                        context: context,
                        removeTop: true,
                        removeBottom: true,
                        removeLeft: true,
                        removeRight: true,
                        child: Theme(
                          data: short
                              ? theme.copyWith(
                                  appBarTheme: theme.appBarTheme.copyWith(toolbarHeight: shortToolbarHeight),
                                )
                              : theme,
                          child: child,
                        ),
                      ),
                    ),
                  ),
                  const Positioned(top: 8, left: 8, right: 8, child: _MessageOverlay()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemoRibbon extends StatelessWidget {
  const _DemoRibbon();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      color: const Color(0xFFFFD54F),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      child: const Text(
        'デモモード ・ 本物のロボットは動きません',
        textAlign: TextAlign.center,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: Color(0xFF4A3500)),
      ),
    );
  }
}

/// Connection, robot, mode and recording at a glance, plus the emergency stop.
/// While the robot does not answer, a button opens the panel "ロボットとの接続".
class StatusBar extends StatelessWidget {
  const StatusBar({super.key});

  static const Color okColor = Color(0xFF2E7D32);

  /// The button "再接続" (for tests).
  static const Key reconnectKey = ValueKey<String>('frame-robot-reconnect');

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    final scheme = Theme.of(context).colorScheme;
    final short = WindowLayout.of(context).short;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surfaceContainer,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      padding: EdgeInsets.fromLTRB(12, short ? 3 : 6, 8, short ? 3 : 6),
      child: ListenableBuilder(
        listenable: Listenable.merge([session.link, session.status]),
        builder: (context, _) {
          final link = session.link.value;
          final status = session.status.value;
          final robotSilent = link == LinkState.online && !status.robotOnline;
          return Row(
            children: [
              Expanded(
                child: _StatusLines(link: link, status: status),
              ),
              if (robotSilent) ...[
                const SizedBox(width: 6),
                FilledButton.tonal(
                  key: reconnectKey,
                  style: FilledButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 10)),
                  onPressed: () => showRobotLinkPanelFromFrame(services),
                  child: const Text('再接続'),
                ),
              ],
              const SizedBox(width: 8),
              const EmergencyStopButton(),
            ],
          );
        },
      ),
    );
  }
}

class _StatusLines extends StatelessWidget {
  const _StatusLines({required this.link, required this.status});

  final LinkState link;
  final pb.SystemStatus status;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final strong = theme.textTheme.bodyMedium!.copyWith(fontWeight: FontWeight.w700, height: 1.25);
    final normal = theme.textTheme.bodyMedium!.copyWith(color: scheme.onSurfaceVariant, height: 1.25);

    Widget line(List<Widget> children) => Row(children: children);
    Widget text(String value, TextStyle style) => Flexible(
      child: Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: style),
    );
    Widget spinner() => const Padding(
      padding: EdgeInsets.only(right: 6),
      child: SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 2)),
    );

    if (link == LinkState.connecting) {
      return line([spinner(), text('サーバーに接続しています…', strong)]);
    }
    if (link == LinkState.offline) {
      return line([
        Icon(Icons.cloud_off, size: 18, color: scheme.error),
        const SizedBox(width: 6),
        text('接続が切れています', strong.copyWith(color: scheme.error)),
      ]);
    }

    final online = status.robotOnline;
    final robotColor = online ? StatusBar.okColor : scheme.error;
    final recording = status.recording.active;
    final String modeText;
    if (status.modeReady) {
      modeText = modeLabel(status);
    } else {
      modeText = status.modeDetail.isEmpty ? '切り替え中…' : '切り替え中: ${status.modeDetail}';
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        line([
          Icon(Icons.smart_toy, size: 18, color: robotColor),
          const SizedBox(width: 4),
          text(online ? 'オンライン' : '応答なし', strong.copyWith(color: robotColor)),
          if (recording) ...[
            const SizedBox(width: 10),
            const Icon(Icons.fiber_manual_record, size: 14, color: Color(0xFFD50000)),
            const SizedBox(width: 2),
            text('録画中 ${formatClock(status.recording.duration)}', strong.copyWith(color: const Color(0xFFB71C1C))),
          ],
        ]),
        const SizedBox(height: 2),
        line([if (!status.modeReady) spinner(), text(modeText, normal)]),
      ],
    );
  }
}

/// What is wrong right now according to the server (`SystemStatus.warnings`),
/// one line per sentence, for as long as the server reports it.
///
/// It is part of the frame's column, below the status bar: it takes its own
/// room instead of lying over the emergency stop, a joystick or a map, and
/// the room opens and closes smoothly.
class WarningStrip extends StatelessWidget {
  const WarningStrip({super.key});

  static const Color background = Color(0xFFFFE08A);
  static const Color foreground = Color(0xFF3E2C00);

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context).session;
    return ListenableBuilder(
      listenable: Listenable.merge([session.link, session.status]),
      builder: (context, _) {
        // Without a connection the last status is old news.
        final warnings = session.link.value == LinkState.online
            ? session.status.value.warnings.map((w) => w.trim()).where((w) => w.isNotEmpty).toSet().toList()
            : const <String>[];
        return AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: warnings.isEmpty ? const SizedBox(width: double.infinity) : _WarningLines(warnings: warnings),
        );
      },
    );
  }
}

class _WarningLines extends StatelessWidget {
  const _WarningLines({required this.warnings});

  final List<String> warnings;

  @override
  Widget build(BuildContext context) {
    // Many long warnings must not push the screen itself away: beyond a
    // third of the height the strip scrolls.
    final maxHeight = (MediaQuery.sizeOf(context).height * 0.33).clamp(96.0, 400.0);
    return Semantics(
      container: true,
      liveRegion: true,
      label: '注意',
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(maxHeight: maxHeight),
        decoration: const BoxDecoration(
          color: WarningStrip.background,
          border: Border(bottom: BorderSide(color: Color(0xFFD9A400))),
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(12, 5, 12, 5),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final w in warnings)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 1),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 1),
                        child: Icon(Icons.warning_amber, size: 18, color: WarningStrip.foreground),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          w,
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 1.35,
                            fontWeight: FontWeight.w700,
                            color: WarningStrip.foreground,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Sends `Stop`, more than once when the first attempt does not get through,
/// and tells the user what happened.
Future<void> emergencyStop(AppServices services) async {
  services.drive.emergencyStop();
  ApiException? failure;
  for (var attempt = 0; attempt < 3; attempt++) {
    if (attempt > 0) await Future<void>.delayed(const Duration(milliseconds: 300));
    try {
      final ack = await services.api.stop();
      if (ack.ok) {
        services.messenger.info(ack.message.isEmpty ? '停止しました' : ack.message);
      } else {
        services.messenger.warning(ack.message.isEmpty ? '停止できませんでした' : ack.message);
      }
      return;
    } on ApiException catch (e) {
      failure = e;
    }
  }
  services.messenger.error('停止の指示が届きませんでした(${failure?.userMessage ?? ''})');
}

/// The red button that is on every screen. It always has its words and is
/// never lower than [minHeight].
class EmergencyStopButton extends StatelessWidget {
  const EmergencyStopButton({super.key});

  /// Height where height is short (a phone on its side); 52 otherwise.
  static const double minHeight = 48;

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final short = WindowLayout.of(context).short;
    return FilledButton.icon(
      style: FilledButton.styleFrom(
        backgroundColor: const Color(0xFFD50000),
        foregroundColor: const Color(0xFFFFFFFF),
        minimumSize: Size(118, short ? minHeight : 52),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        textStyle: const TextStyle(fontFamily: 'Roboto', fontSize: 17, fontWeight: FontWeight.w700),
      ),
      onPressed: () => unawaited(emergencyStop(services)),
      icon: const Icon(Icons.pan_tool, size: 20),
      label: const Text('緊急停止'),
    );
  }
}

class _OfflineBanner extends StatelessWidget {
  const _OfflineBanner();

  @override
  Widget build(BuildContext context) {
    final session = AppScope.of(context).session;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ListenableBuilder(
      listenable: Listenable.merge([session.link, session.refusal]),
      builder: (context, _) {
        if (session.link.value != LinkState.offline) return const SizedBox.shrink();
        // The server can be reached but does not let this screen in: its own
        // sentence says why.
        final refusal = session.refusal.value;
        return Container(
          color: scheme.errorContainer,
          padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
          child: Row(
            children: [
              Icon(Icons.cloud_off, color: scheme.onErrorContainer),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      refusal ?? 'サーバーに接続できません',
                      style: theme.textTheme.bodyLarge?.copyWith(
                        color: scheme.onErrorContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      refusal == null ? '自動でつなぎ直しています。パソコンとWi-Fiを確認してください' : '自動でもう一度試しています',
                      style: theme.textTheme.bodySmall?.copyWith(color: scheme.onErrorContainer),
                    ),
                  ],
                ),
              ),
              TextButton(onPressed: session.retryNow, child: const Text('今すぐ再接続')),
            ],
          ),
        );
      },
    );
  }
}

class _MessageOverlay extends StatelessWidget {
  const _MessageOverlay();

  @override
  Widget build(BuildContext context) {
    final messenger = AppScope.of(context).messenger;
    return ListenableBuilder(
      listenable: messenger,
      builder: (context, _) {
        final messages = messenger.messages;
        if (messages.isEmpty) return const SizedBox.shrink();
        return Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final m in messages)
                  _MessageCard(key: ValueKey(m.id), message: m, onClose: () => messenger.dismiss(m.id)),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MessageCard extends StatelessWidget {
  const _MessageCard({super.key, required this.message, required this.onClose});

  final AppMessage message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (Color background, Color foreground, IconData icon) = switch (message.level) {
      MessageLevel.info => (scheme.inverseSurface, scheme.onInverseSurface, Icons.info_outline),
      MessageLevel.success => (const Color(0xFF1B5E20), const Color(0xFFFFFFFF), Icons.check_circle_outline),
      MessageLevel.warning => (const Color(0xFFFFE9B8), const Color(0xFF4A3500), Icons.warning_amber),
      MessageLevel.error => (scheme.error, scheme.onError, Icons.error_outline),
    };
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Semantics(
        liveRegion: true,
        child: Material(
          color: background,
          elevation: 4,
          borderRadius: BorderRadius.circular(10),
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                Icon(icon, color: foreground, size: 22),
                const SizedBox(width: 10),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Text(message.text, style: TextStyle(color: foreground, fontSize: 15, height: 1.3)),
                  ),
                ),
                IconButton(
                  onPressed: onClose,
                  icon: Icon(Icons.close, color: foreground),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
