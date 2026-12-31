import 'package:material_ui/material_ui.dart';

import '../generated/nav.pb.dart' as pb;
import 'app_scope.dart';
import 'dialogs.dart';
import 'format.dart';

/// Asks for an optional name and starts a recording.
Future<void> startRecordingFlow(BuildContext context) async {
  final services = AppScope.of(context);
  final name = await promptText(
    context,
    title: '録画を始める',
    message: '名前をつけられます。空のままなら、日付と時刻が名前になります。',
    hint: '例: リビング一周',
    ok: '録画を始める',
    allowEmpty: true,
  );
  if (name == null) return;
  await runAck(services, () => services.api.startRecording(name: name), success: '録画を始めました');
}

/// Stops the running recording and reloads the list.
Future<void> stopRecordingFlow(AppServices services) async {
  await runAck(services, services.api.stopRecording, success: '録画データを保存しました');
  await services.recordings.refresh();
}

/// One button that starts a recording or, while one runs, stops it.
class RecordingToggle extends StatefulWidget {
  const RecordingToggle({super.key});

  @override
  State<RecordingToggle> createState() => _RecordingToggleState();
}

class _RecordingToggleState extends State<RecordingToggle> with BusyState {
  @override
  Widget build(BuildContext context) {
    final services = AppScope.of(context);
    return ValueListenableBuilder<pb.SystemStatus>(
      valueListenable: services.session.status,
      builder: (context, status, _) {
        final rec = status.recording;
        if (rec.active) {
          return OutlinedButton.icon(
            onPressed: busy ? null : () => guard(() => stopRecordingFlow(services)),
            icon: const Icon(Icons.stop_circle, color: Color(0xFFD50000)),
            label: Text('録画を止める(${formatClock(rec.duration)})'),
          );
        }
        return OutlinedButton.icon(
          onPressed: busy ? null : () => guard(() => startRecordingFlow(context)),
          icon: const Icon(Icons.fiber_manual_record, color: Color(0xFFD50000)),
          label: const Text('録画を始める'),
        );
      },
    );
  }
}
