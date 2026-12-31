import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'src/api/channel_factory.dart';
import 'src/api/fake/fake_robot_api.dart';
import 'src/api/grpc_robot_api.dart';
import 'src/api/robot_api.dart';
import 'src/app.dart';
import 'src/platform/launch_config.dart';
import 'src/platform/session_store.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  if (kIsWeb) {
    // A long press on the map means "go here", not the browser's menu.
    BrowserContextMenu.disableContextMenu();
  }

  // `?demo=1` uses the simulated robot; otherwise the server the page was
  // loaded from, or the one given with `?api=http://host:port`.
  final config = LaunchConfig.fromLocation(Uri.base, platformSessionStore());
  final RobotApi api = config.demo
      ? FakeRobotApi(lidarSilent: config.demoWarning)
      : GrpcRobotApi(openChannel(config.endpoint));

  runApp(
    _AfterFirstFrame(
      child: RobotApp(api: api, config: config),
    ),
  );
}

/// Shows nothing for the very first frame and [child] from the second on.
///
/// The browser can hand the keyboard focus to the page between the moment
/// Flutter has built the widgets and the moment it has laid them out for the
/// first time. Flutter then looks for the first focusable widget by position,
/// finds widgets without a position, and reports "RenderBox was not laid
/// out". With nothing focusable in the first frame that cannot happen.
class _AfterFirstFrame extends StatefulWidget {
  const _AfterFirstFrame({required this.child});

  final Widget child;

  @override
  State<_AfterFirstFrame> createState() => _AfterFirstFrameState();
}

class _AfterFirstFrameState extends State<_AfterFirstFrame> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _ready = true);
    });
  }

  @override
  Widget build(BuildContext context) => _ready ? widget.child : const SizedBox.expand();
}
