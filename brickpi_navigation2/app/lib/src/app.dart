import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'api/robot_api.dart';
import 'generated/nav.pb.dart' as pb;
import 'map/map_raster.dart';
import 'platform/launch_config.dart';
import 'routes.dart';
import 'screens/drive_screen.dart';
import 'screens/editor_screen.dart';
import 'screens/home_screen.dart';
import 'screens/map_cleanup_screen.dart';
import 'screens/mapping_screen.dart';
import 'screens/maps_screen.dart';
import 'screens/navigation_screen.dart';
import 'screens/recordings_screen.dart';
import 'state/drive_controller.dart';
import 'state/list_store.dart';
import 'state/messenger.dart';
import 'state/robot_session.dart';
import 'state/shown_map.dart';
import 'theme.dart';
import 'widgets/app_frame.dart';
import 'widgets/app_scope.dart';

/// The whole app around one [RobotApi].
///
/// It owns everything that lives as long as the app (the live stream, the
/// drive controller, the lists of maps and recordings) and closes [api] when
/// it goes away.
class RobotApp extends StatefulWidget {
  const RobotApp({
    super.key,
    required this.api,
    required this.config,
    this.initialRoute,
    this.decodeMap = decodeMapPng,
  });

  final RobotApi api;
  final LaunchConfig config;

  /// The screen to start on; null means the one named in the browser's
  /// address (the part after `#`).
  final String? initialRoute;

  /// Replaced in tests, where pictures cannot be decoded.
  final MapPngDecoder decodeMap;

  @override
  State<RobotApp> createState() => _RobotAppState();
}

class _RobotAppState extends State<RobotApp> with WidgetsBindingObserver {
  late final AppServices _services;
  late final ShownMap _shownMap;
  late final ThemeData _theme = buildAppTheme();
  StreamSubscription<pb.Notice>? _notices;

  LinkState _lastLink = LinkState.connecting;
  pb.Mode _lastMode = pb.Mode.MODE_UNSPECIFIED;
  bool _lastReady = false;
  bool _lastRecording = false;

  @override
  void initState() {
    super.initState();
    final api = widget.api;
    final session = RobotSession(api);
    _shownMap = ShownMap(session);
    _services = AppServices(
      api: api,
      config: widget.config,
      session: session,
      drive: DriveController(api),
      messenger: Messenger(),
      liveMap: RasterNotifier(_shownMap, decode: widget.decodeMap),
      maps: ListStore<pb.MapInfo>(api.listMaps),
      recordings: ListStore<pb.RecordingInfo>(api.listRecordings),
      decodeMap: widget.decodeMap,
    );
    session.link.addListener(_onStateChanged);
    session.status.addListener(_onStateChanged);
    _notices = session.notices.listen(_onNotice);
    WidgetsBinding.instance.addObserver(this);
    session.start();
  }

  /// Reloads the lists when something happened that may have changed them:
  /// the connection came (back), a mode change finished (a map was saved),
  /// a recording started or stopped.
  void _onStateChanged() {
    final session = _services.session;
    final link = session.link.value;
    final status = session.status.value;
    final cameOnline = link == LinkState.online && _lastLink != LinkState.online;
    final modeSettled = status.modeReady && (!_lastReady || status.mode != _lastMode);
    final recordingChanged = status.recording.active != _lastRecording;
    _lastLink = link;
    _lastMode = status.mode;
    _lastReady = status.modeReady;
    _lastRecording = status.recording.active;
    if (link != LinkState.online) return;
    if (cameOnline || modeSettled) unawaited(_services.maps.refresh());
    if (cameOnline || modeSettled || recordingChanged) unawaited(_services.recordings.refresh());
  }

  void _onNotice(pb.Notice notice) {
    final level = switch (notice.level) {
      pb.Notice_Level.WARNING => MessageLevel.warning,
      pb.Notice_Level.ERROR => MessageLevel.error,
      _ => MessageLevel.info,
    };
    _services.messenger.show(notice.text, level: level);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // A hidden tab must not keep driving the robot.
    if (state != AppLifecycleState.resumed) _services.drive.release();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_notices?.cancel());
    final s = _services;
    s.session.link.removeListener(_onStateChanged);
    s.session.status.removeListener(_onStateChanged);
    s.liveMap.dispose();
    _shownMap.dispose();
    s.drive.dispose();
    s.messenger.dispose();
    s.maps.dispose();
    s.recordings.dispose();
    s.session.dispose();
    unawaited(widget.api.close());
    super.dispose();
  }

  static Route<void> _route(RouteSettings settings) {
    final uri = Uri.tryParse(settings.name ?? Routes.home) ?? Uri(path: Routes.home);
    final Widget screen = switch (uri.path) {
      Routes.mapping => const MappingScreen(),
      Routes.editor => EditorScreen(mapName: uri.queryParameters['map']),
      Routes.navigate => const NavigationScreen(),
      Routes.drive => const DriveScreen(),
      Routes.recordings => const RecordingsScreen(),
      Routes.maps => const MapsScreen(),
      Routes.cleanup => MapCleanupScreen(mapName: uri.queryParameters['map']),
      _ => const HomeScreen(),
    };
    // Screens change at once: no animation over a live map.
    return PageRouteBuilder<void>(
      settings: settings,
      pageBuilder: (context, animation, secondaryAnimation) => screen,
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      services: _services,
      child: MaterialApp(
        title: 'brickpi_navigation2',
        debugShowCheckedModeBanner: false,
        locale: const Locale('ja'),
        supportedLocales: const [Locale('ja')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        theme: _theme,
        navigatorKey: _services.navigatorKey,
        initialRoute: widget.initialRoute,
        onGenerateRoute: _route,
        builder: (context, child) => AppFrame(child: child ?? const SizedBox.shrink()),
      ),
    );
  }
}
