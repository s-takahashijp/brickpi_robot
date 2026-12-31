import 'package:material_ui/material_ui.dart';

import '../map/map_view.dart';
import '../state/availability.dart';
import '../state/shown_map.dart';
import '../widgets/app_scope.dart';
import '../widgets/breakpoints.dart';
import '../widgets/common.dart';
import '../widgets/joystick.dart';
import '../widgets/recording_actions.dart';

/// Driving by hand: the joystick (it lies on the map and can be put anywhere),
/// the speed limit, and the live map when the server is showing one.
class DriveScreen extends StatefulWidget {
  const DriveScreen({super.key});

  @override
  State<DriveScreen> createState() => _DriveScreenState();
}

class _DriveScreenState extends State<DriveScreen> {
  final MapViewController _map = MapViewController();

  @override
  void dispose() {
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    final session = services.session;
    return Scaffold(
      appBar: AppBar(title: const Text('手動で動かす')),
      body: ListenableBuilder(
        listenable: Listenable.merge([session.link, session.status, session.places, services.liveMap]),
        builder: (context, _) {
          final status = session.status.value;
          final can = availabilityOf(
            HomeAction.drive,
            link: session.link.value,
            status: status,
            mapsLoaded: false,
            mapCount: 0,
            hasCharger: false,
          );
          return KeyboardDrive(
            enabled: can.enabled,
            child: MapAndPanel(
              mapFlex: 65,
              panelFlex: 35,
              panelMaxHeight: 200,
              floating: (context, mapArea) => FloatingDriveStick(screen: 'drive', home: mapArea, enabled: can.enabled),
              map: MapView(
                controller: _map,
                raster: services.liveMap,
                pose: session.pose,
                scan: session.scan,
                nav: session.nav,
                status: session.status,
                places: placesForStatus(status, session.places.value),
                emptyText: '地図は表示されていません\n(地図を作っているときと、移動モードのときに表示されます)',
                // The joystick lies on the lower part.
                emptyTextAlignment: Alignment.topCenter,
              ),
              panel: _DrivePanel(can: can),
            ),
          );
        },
      ),
    );
  }
}

/// Speed, recording and, when the robot does not obey, the reason.
class _DrivePanel extends StatelessWidget {
  const _DrivePanel({required this.can});

  final Availability can;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final layout = WindowLayout.of(context);
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Column(
        children: [
          DriveControls(enabled: can.enabled, disabledReason: can.reason),
          const SizedBox(height: 8),
          const RecordingToggle(),
          // Where a keyboard is likely.
          if (!layout.compact) ...[
            const SizedBox(height: 12),
            Text(
              'キーボードの矢印キー(または W A S D)でも動かせます',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}
