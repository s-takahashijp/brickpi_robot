import 'package:flutter/widgets.dart';

import '../api/robot_api.dart';
import '../generated/nav.pb.dart' as pb;
import '../map/map_raster.dart';
import '../platform/launch_config.dart';
import '../platform/local_store.dart';
import '../state/drive_controller.dart';
import '../state/list_store.dart';
import '../state/messenger.dart';
import '../state/robot_session.dart';
import '../state/stick_places.dart';

/// Everything the screens share. Created and disposed by `RobotApp`.
class AppServices {
  AppServices({
    required this.api,
    required this.config,
    required this.session,
    required this.drive,
    required this.messenger,
    required this.liveMap,
    required this.maps,
    required this.recordings,
    required this.decodeMap,
    StickPlaces? stickPlaces,
    GlobalKey<NavigatorState>? navigatorKey,
  }) : stickPlaces = stickPlaces ?? StickPlaces(platformLocalStore()),
       navigatorKey = navigatorKey ?? GlobalKey<NavigatorState>();

  final RobotApi api;
  final LaunchConfig config;
  final RobotSession session;
  final DriveController drive;
  final Messenger messenger;

  /// The decoded picture of the map the server is showing (being built or in
  /// use); null when there is none.
  final RasterNotifier liveMap;

  final ListStore<pb.MapInfo> maps;
  final ListStore<pb.RecordingInfo> recordings;

  /// Turns the PNG of a map into a picture (replaced in tests).
  final MapPngDecoder decodeMap;

  /// Where the user has put the on-screen joystick (kept by the browser).
  final StickPlaces stickPlaces;

  /// The navigator of the screens. The frame around them is not below it
  /// and opens dialogs through this key.
  final GlobalKey<NavigatorState> navigatorKey;
}

/// Gives the widgets below access to the [AppServices].
class AppScope extends InheritedWidget {
  const AppScope({super.key, required this.services, required super.child});

  final AppServices services;

  static AppServices of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'No AppScope above this widget');
    return scope!.services;
  }

  @override
  bool updateShouldNotify(AppScope oldWidget) => oldWidget.services != services;
}
