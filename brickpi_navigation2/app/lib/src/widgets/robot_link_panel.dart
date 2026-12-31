import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../api/robot_api.dart';
import '../generated/nav.pb.dart' as pb;
import '../state/robot_session.dart';
import 'app_frame.dart';
import 'app_scope.dart';
import 'breakpoints.dart';
import 'dialogs.dart';

/// What one line of the check list says.
enum LinkCheckState {
  /// Works.
  ok,

  /// Does not work.
  problem,

  /// Cannot be told (the step before it does not work).
  unknown,

  /// Under way: connecting, starting.
  working,
}

/// The navigators that show the panel right now.
final Expando<bool> _panelOpen = Expando<bool>();

/// Opens the panel "ロボットとの接続": how far the connection to the robot
/// reaches, and the button that starts the robot's programs (again).
///
/// A dialog in windows with room, the whole screen on a phone. Does nothing
/// when the panel is open already. [context] must be below the navigator.
Future<void> showRobotLinkPanel(BuildContext context) async {
  final navigator = Navigator.of(context, rootNavigator: true);
  if (_panelOpen[navigator] ?? false) return;
  _panelOpen[navigator] = true;
  try {
    await showDialog<void>(context: context, builder: (context) => const RobotLinkPanel());
  } finally {
    _panelOpen[navigator] = false;
  }
}

/// The same from the frame around the screens, which is not below the
/// navigator itself.
void showRobotLinkPanelFromFrame(AppServices services) {
  final context = services.navigatorKey.currentState?.overlay?.context;
  if (context != null) unawaited(showRobotLinkPanel(context));
}

/// The content of the panel; see [showRobotLinkPanel].
///
/// While it is shown it asks the server for the state of the connection every
/// [pollEvery], but not while the app itself has no connection to the server.
class RobotLinkPanel extends StatefulWidget {
  const RobotLinkPanel({super.key});

  static const Duration pollEvery = Duration(seconds: 2);

  /// How long the panel waits for data after the robot's programs were
  /// started before it lets the user try again.
  static const Duration restartTimeout = Duration(seconds: 60);

  /// A robot whose data still arrives this long after a restart was asked
  /// for is taken as back, even if the panel never saw it gone.
  static const Duration restartGrace = Duration(seconds: 10);

  static const String title = 'ロボットとの接続';
  static const String progressText = '起動しています…';
  static const String successText = 'ロボットとつながりました';
  static const String timeoutText = 'まだデータが届いていません。下の案内を確認して、もう一度お試しください';
  static const String serverAdvice = 'パソコンでサーバーが動いているか、Wi-Fiがつながっているか確認してください';

  // Keys for tests.
  static const Key serverItemKey = ValueKey<String>('robot-link-server');
  static const Key computerItemKey = ValueKey<String>('robot-link-computer');
  static const Key programsItemKey = ValueKey<String>('robot-link-programs');
  static const Key dataItemKey = ValueKey<String>('robot-link-data');
  static const Key motorBoardItemKey = ValueKey<String>('robot-link-motor-board');
  static const Key lidarFrontItemKey = ValueKey<String>('robot-link-lidar-front');
  static const Key lidarRearItemKey = ValueKey<String>('robot-link-lidar-rear');
  static const Key imuItemKey = ValueKey<String>('robot-link-imu');
  static const Key restartButtonKey = ValueKey<String>('robot-link-restart');
  static const Key refreshButtonKey = ValueKey<String>('robot-link-refresh');
  static const Key closeButtonKey = ValueKey<String>('robot-link-close');
  static const Key adviceKey = ValueKey<String>('robot-link-advice');
  static const Key progressKey = ValueKey<String>('robot-link-progress');

  @override
  State<RobotLinkPanel> createState() => _RobotLinkPanelState();
}

enum _NoteLevel { success, warning, error }

class _RobotLinkPanelState extends State<RobotLinkPanel> {
  late AppServices _services;
  bool _started = false;
  Timer? _poll;

  /// The newest answer of the server; null while there is none.
  pb.RobotLink? _link;

  /// Why the state could not be read.
  String? _fetchError;
  bool _fetching = false;

  // ---- starting the robot's programs ----
  /// From the tap on the button until data arrives again or time is up.
  bool _restarting = false;

  /// The data was seen gone since the restart was asked for (or enough time
  /// has passed): data that arrives now comes from the new programs.
  bool _sawDown = false;
  Timer? _deadline;
  Timer? _grace;

  /// The outcome of the last attempt, shown until the next one.
  String? _note;
  _NoteLevel _noteLevel = _NoteLevel.warning;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _services = AppScope.of(context);
    _services.session.link.addListener(_onSessionLink);
    _poll = Timer.periodic(RobotLinkPanel.pollEvery, (_) => unawaited(_refresh()));
    unawaited(_refresh());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _deadline?.cancel();
    _grace?.cancel();
    if (_started) _services.session.link.removeListener(_onSessionLink);
    super.dispose();
  }

  void _onSessionLink() {
    if (!mounted) return;
    if (_services.session.isOnline) {
      unawaited(_refresh());
    } else {
      // Without the server nothing is known about the robot.
      setState(() {
        _link = null;
        _fetchError = null;
      });
    }
  }

  Future<void> _refresh() async {
    final session = _services.session;
    if (_fetching || !session.isOnline) return;
    _fetching = true;
    try {
      final link = await _services.api.getRobotLink();
      if (!mounted || !session.isOnline) return;
      setState(() {
        _link = link;
        _fetchError = null;
      });
      _watchRestart(link);
    } on ApiException catch (e) {
      if (!mounted || !session.isOnline) return;
      setState(() {
        _link = null;
        _fetchError = e.userMessage;
      });
    } finally {
      _fetching = false;
    }
  }

  /// The button "状態を更新": asks again now. Without a connection to the
  /// server it lets the session try at once (it keeps trying by itself too).
  void _refreshNow() {
    final session = _services.session;
    if (session.link.value == LinkState.offline) session.retryNow();
    unawaited(_refresh());
  }

  void _watchRestart(pb.RobotLink link) {
    if (!_restarting) return;
    if (!link.dataArriving) {
      _sawDown = true;
    } else if (_sawDown) {
      _endRestart();
      setState(() {
        _note = RobotLinkPanel.successText;
        _noteLevel = _NoteLevel.success;
      });
    }
  }

  void _endRestart() {
    _deadline?.cancel();
    _deadline = null;
    _grace?.cancel();
    _grace = null;
    _restarting = false;
  }

  Future<void> _restart() async {
    final link = _link;
    if (link == null || _restarting || !link.canRestart) return;
    if (link.dataArriving) {
      // The robot is in use right now: ask first.
      final yes = await confirm(
        context,
        title: 'ロボットに接続し直しますか?',
        // The server says what it will restart: everything, or only the parts that are down.
        message: link.restartPlan.isNotEmpty
            ? link.restartPlan
            : 'ロボットのプログラムをいったん止めて、起動し直します。'
                  '20 秒ほどロボットを動かせません。地図の上の現在地は、つながったあとで探し直します。',
        yes: '再接続する',
      );
      if (!yes || !mounted || _restarting) return;
    }
    setState(() {
      _restarting = true;
      _sawDown = false;
      _note = null;
    });
    _deadline = Timer(RobotLinkPanel.restartTimeout, () {
      if (!mounted || !_restarting) return;
      _endRestart();
      setState(() {
        _note = RobotLinkPanel.timeoutText;
        _noteLevel = _NoteLevel.warning;
      });
    });
    _grace = Timer(RobotLinkPanel.restartGrace, () => _sawDown = true);

    final (refusal, level) = await _askForRestart();
    if (!mounted) return;
    if (refusal.isNotEmpty) {
      _endRestart();
      setState(() {
        _note = refusal;
        _noteLevel = level;
      });
    }
    unawaited(_refresh());
  }

  /// Asks the server to start the robot's programs. The sentence is empty
  /// when the server took the request, otherwise it says why not.
  ///
  /// A function of its own that always returns both values: as a nullable
  /// local that was only assigned on failure, the sentence came out non-null
  /// after the `await` in the release build for the web, and every restart
  /// looked refused.
  Future<(String, _NoteLevel)> _askForRestart() async {
    try {
      final ack = await _services.api.restartRobot();
      if (ack.ok) return ('', _NoteLevel.warning);
      return (ack.message.isEmpty ? 'いまはできません' : ack.message, _NoteLevel.warning);
    } on ApiException catch (e) {
      return (e.userMessage, _NoteLevel.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final layout = WindowLayout.of(context);
    final session = _services.session;
    return ListenableBuilder(
      listenable: Listenable.merge([session.link, session.refusal]),
      builder: (context, _) {
        final body = _body(context, layout, session.link.value, session.refusal.value);
        if (layout.compact) return Dialog.fullscreen(child: body);
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
          child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 520), child: body),
        );
      },
    );
  }

  Widget _body(BuildContext context, WindowLayout layout, LinkState serverLink, String? serverRefusal) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final fullScreen = layout.compact;
    final link = serverLink == LinkState.online ? _link : null;
    final reachable = link?.reachable ?? false;
    final programs = link?.programs ?? pb.RobotLink_Programs.PROGRAMS_UNSPECIFIED;
    final connected = link != null && link.dataArriving;

    // ---- the check list ----
    final LinkCheckItem serverItem = switch (serverLink) {
      LinkState.online => const LinkCheckItem(
        key: RobotLinkPanel.serverItemKey,
        title: 'パソコンのサーバー',
        state: LinkCheckState.ok,
        text: 'つながっています',
      ),
      LinkState.connecting => const LinkCheckItem(
        key: RobotLinkPanel.serverItemKey,
        title: 'パソコンのサーバー',
        state: LinkCheckState.working,
        text: '接続しています…',
      ),
      LinkState.offline => LinkCheckItem(
        key: RobotLinkPanel.serverItemKey,
        title: 'パソコンのサーバー',
        state: LinkCheckState.problem,
        text: serverRefusal == null ? '接続できません(自動でつなぎ直しています)' : '接続できません',
      ),
    };

    final address = link == null || link.address.isEmpty ? '' : '(${link.address})';
    final computerItem = LinkCheckItem(
      key: RobotLinkPanel.computerItemKey,
      title: 'ロボットのコンピューター',
      state: link == null ? LinkCheckState.unknown : (reachable ? LinkCheckState.ok : LinkCheckState.problem),
      text: link == null ? '不明' : (reachable ? '応答があります$address' : '応答がありません$address'),
    );

    final (LinkCheckState programsState, String programsText) = link == null
        ? (LinkCheckState.unknown, '不明')
        : switch (programs) {
            pb.RobotLink_Programs.PROGRAMS_RUNNING => (LinkCheckState.ok, '動作中'),
            pb.RobotLink_Programs.PROGRAMS_STARTING => (LinkCheckState.working, '起動中'),
            pb.RobotLink_Programs.PROGRAMS_STOPPED => (
              _restarting ? LinkCheckState.working : LinkCheckState.problem,
              '停止中',
            ),
            pb.RobotLink_Programs.PROGRAMS_FAILED => (
              _restarting ? LinkCheckState.working : LinkCheckState.problem,
              '異常終了',
            ),
            _ => (LinkCheckState.unknown, '不明'),
          };
    final programsItem = LinkCheckItem(
      key: RobotLinkPanel.programsItemKey,
      title: 'ロボットのプログラム',
      state: programsState,
      text: programsText,
    );

    final waitingForData =
        link != null && !link.dataArriving && (_restarting || programs == pb.RobotLink_Programs.PROGRAMS_STARTING);
    final dataItem = LinkCheckItem(
      key: RobotLinkPanel.dataItemKey,
      title: 'センサーのデータ',
      state: link == null
          ? LinkCheckState.unknown
          : connected
          ? LinkCheckState.ok
          : (waitingForData ? LinkCheckState.working : LinkCheckState.problem),
      text: link == null ? '不明' : (connected ? '届いています' : (waitingForData ? '届くのを待っています…' : '届いていません')),
    );

    // What the robot's computer sees of its devices says something only
    // while it answers and its programs are at work.
    final devicesKnown =
        link != null && reachable && (programs == pb.RobotLink_Programs.PROGRAMS_RUNNING || link.dataArriving);
    LinkDeviceChip device(Key key, String label, bool Function(pb.RobotLink) ok) => LinkDeviceChip(
      key: key,
      label: label,
      state: !devicesKnown ? LinkCheckState.unknown : (ok(link) ? LinkCheckState.ok : LinkCheckState.problem),
    );
    final devices = Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 2),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: [
          device(RobotLinkPanel.motorBoardItemKey, 'モーターの基板', (l) => l.motorBoard),
          device(RobotLinkPanel.lidarFrontItemKey, 'LiDAR 前', (l) => l.lidarFront),
          device(RobotLinkPanel.lidarRearItemKey, 'LiDAR 後', (l) => l.lidarRear),
          device(RobotLinkPanel.imuItemKey, 'IMU', (l) => l.imu),
        ],
      ),
    );

    // ---- what to do ----
    final String advice;
    if (serverLink == LinkState.offline) {
      advice = serverRefusal ?? RobotLinkPanel.serverAdvice;
    } else if (serverLink == LinkState.connecting) {
      advice = '';
    } else if (link != null) {
      advice = link.advice.trim();
    } else {
      advice = _fetchError == null ? '' : 'ロボットとの接続の状態を調べられません($_fetchError)';
    }

    final note = _note;
    final blocked = link != null && !link.canRestart;
    final blockedReason = blocked
        ? (link.restartBlocked.trim().isEmpty ? 'いまは接続の操作ができません' : link.restartBlocked.trim())
        : null;

    // ---- buttons ----
    // "再接続する" while everything runs; "接続する" otherwise.
    final reconnect =
        connected &&
        (programs == pb.RobotLink_Programs.PROGRAMS_RUNNING || programs == pb.RobotLink_Programs.PROGRAMS_STARTING);
    final canPress = link != null && link.canRestart && !_restarting;
    final restartLabel = Text(reconnect ? '再接続する' : '接続する');
    final restartIcon = Icon(reconnect ? Icons.restart_alt : Icons.link);
    final onRestart = canPress ? () => unawaited(_restart()) : null;
    final buttons = Wrap(
      alignment: WrapAlignment.end,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        TextButton(
          key: RobotLinkPanel.closeButtonKey,
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('閉じる'),
        ),
        // On a narrow phone the three buttons fit in one row without this icon.
        if (layout.size.width < 400)
          OutlinedButton(key: RobotLinkPanel.refreshButtonKey, onPressed: _refreshNow, child: const Text('状態を更新'))
        else
          OutlinedButton.icon(
            key: RobotLinkPanel.refreshButtonKey,
            onPressed: _refreshNow,
            icon: const Icon(Icons.refresh),
            label: const Text('状態を更新'),
          ),
        if (reconnect)
          FilledButton.tonalIcon(
            key: RobotLinkPanel.restartButtonKey,
            onPressed: onRestart,
            icon: restartIcon,
            label: restartLabel,
          )
        else
          FilledButton.icon(
            key: RobotLinkPanel.restartButtonKey,
            onPressed: onRestart,
            icon: restartIcon,
            label: restartLabel,
          ),
      ],
    );

    final content = <Widget>[
      serverItem,
      computerItem,
      programsItem,
      dataItem,
      devices,
      if (_restarting)
        Padding(
          key: RobotLinkPanel.progressKey,
          padding: const EdgeInsets.only(top: 10),
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  RobotLinkPanel.progressText,
                  style: theme.textTheme.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
      if (note != null)
        _NoteBox(
          text: note,
          icon: switch (_noteLevel) {
            _NoteLevel.success => Icons.check_circle_outline,
            _NoteLevel.warning => Icons.warning_amber,
            _NoteLevel.error => Icons.error_outline,
          },
          background: switch (_noteLevel) {
            _NoteLevel.success => const Color(0xFFDDF2DE),
            _NoteLevel.warning => WarningStrip.background,
            _NoteLevel.error => scheme.errorContainer,
          },
          foreground: switch (_noteLevel) {
            _NoteLevel.success => const Color(0xFF1B5E20),
            _NoteLevel.warning => WarningStrip.foreground,
            _NoteLevel.error => scheme.onErrorContainer,
          },
        ),
      if (advice.isNotEmpty)
        _NoteBox(
          key: RobotLinkPanel.adviceKey,
          text: advice,
          icon: Icons.tips_and_updates_outlined,
          background: WarningStrip.background,
          foreground: WarningStrip.foreground,
          strong: true,
        ),
      if (blockedReason != null)
        Padding(
          padding: const EdgeInsets.only(top: 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.lock_outline, size: 18, color: scheme.onSurfaceVariant),
              const SizedBox(width: 8),
              Expanded(
                child: Text(blockedReason, style: theme.textTheme.bodyMedium?.copyWith(color: const Color(0xFF8A4B00))),
              ),
            ],
          ),
        ),
    ];

    // Where height is short the buttons scroll with the rest; otherwise
    // they stay in view below it.
    final pinned = !layout.short;
    return Semantics(
      container: true,
      label: RobotLinkPanel.title,
      child: Column(
        mainAxisSize: fullScreen ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 4, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    RobotLinkPanel.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleLarge?.copyWith(fontSize: 19),
                  ),
                ),
                IconButton(tooltip: '閉じる', onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
              ],
            ),
          ),
          Flexible(
            fit: fullScreen ? FlexFit.tight : FlexFit.loose,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...content,
                  if (!pinned) Padding(padding: const EdgeInsets.only(top: 14), child: buttons),
                ],
              ),
            ),
          ),
          if (pinned) Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 12), child: buttons),
        ],
      ),
    );
  }
}

/// The mark in front of a line of the check list.
class _StateMark extends StatelessWidget {
  const _StateMark({required this.state, this.size = 24});

  final LinkCheckState state;
  final double size;

  static String label(LinkCheckState state) => switch (state) {
    LinkCheckState.ok => '正常',
    LinkCheckState.problem => '問題あり',
    LinkCheckState.unknown => '不明',
    LinkCheckState.working => '確認中',
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return switch (state) {
      LinkCheckState.ok => Icon(Icons.check_circle, size: size, color: StatusBar.okColor),
      LinkCheckState.problem => Icon(Icons.error, size: size, color: scheme.error),
      LinkCheckState.unknown => Icon(Icons.help_outline, size: size, color: scheme.onSurfaceVariant),
      LinkCheckState.working => SizedBox(
        width: size,
        height: size,
        child: Padding(padding: EdgeInsets.all(size / 8), child: const CircularProgressIndicator(strokeWidth: 2.5)),
      ),
    };
  }
}

/// One line of the check list: a mark, what is checked, and what was found.
class LinkCheckItem extends StatelessWidget {
  const LinkCheckItem({super.key, required this.title, required this.state, required this.text});

  final String title;
  final LinkCheckState state;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return MergeSemantics(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Semantics(
              label: _StateMark.label(state),
              child: Padding(
                padding: const EdgeInsets.only(top: 1),
                child: _StateMark(state: state),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700, height: 1.3)),
                  Text(
                    text,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      height: 1.3,
                      color: state == LinkCheckState.problem ? scheme.error : scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One device on the robot, small: a mark and its name.
class LinkDeviceChip extends StatelessWidget {
  const LinkDeviceChip({super.key, required this.label, required this.state});

  final String label;
  final LinkCheckState state;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final String word = switch (state) {
      LinkCheckState.ok => '',
      LinkCheckState.problem => ': 応答なし',
      LinkCheckState.unknown => ': 不明',
      LinkCheckState.working => '',
    };
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.fromLTRB(8, 5, 10, 5),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: _StateMark.label(state),
              child: _StateMark(state: state, size: 18),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                '$label$word',
                style: theme.textTheme.bodySmall?.copyWith(
                  fontSize: 13,
                  color: state == LinkCheckState.problem ? scheme.error : scheme.onSurface,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A sentence that must be read: the server's advice, the outcome of an attempt.
class _NoteBox extends StatelessWidget {
  const _NoteBox({
    super.key,
    required this.text,
    required this.icon,
    required this.background,
    required this.foreground,
    this.strong = false,
  });

  final String text;
  final IconData icon;
  final Color background;
  final Color foreground;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.fromLTRB(10, 8, 12, 8),
          decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(icon, size: 20, color: foreground),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  text,
                  style: TextStyle(
                    fontSize: 14.5,
                    height: 1.4,
                    fontWeight: strong ? FontWeight.w700 : FontWeight.w400,
                    color: foreground,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
