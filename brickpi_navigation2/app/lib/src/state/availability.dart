import '../api/pb_ext.dart';
import '../generated/nav.pb.dart' as pb;
import 'robot_session.dart';

/// The main actions of the home screen.
enum HomeAction { mapping, editor, navigate, charger, drive, recordings, maps }

/// Whether an action can work right now and, if not, why (a sentence for the
/// user).
class Availability {
  const Availability.yes() : enabled = true, reason = '';
  const Availability.no(this.reason) : enabled = false;

  final bool enabled;
  final String reason;

  @override
  String toString() => enabled ? 'Availability.yes' : 'Availability.no($reason)';
}

const String kReasonConnecting = 'サーバーに接続しています…';
const String kReasonOffline = 'サーバーに接続できません';
const String kReasonRobotOffline = 'ロボットが応答していません。電源と Wi-Fi を確認してください';
const String kReasonNoMaps = 'まだ地図がありません。先に「地図を作る」で地図を作ってください';

/// Decides whether [action] makes sense in the current state.
Availability availabilityOf(
  HomeAction action, {
  required LinkState link,
  required pb.SystemStatus status,
  required bool mapsLoaded,
  required int mapCount,
  required bool hasCharger,
}) {
  if (link == LinkState.connecting) return const Availability.no(kReasonConnecting);
  if (link == LinkState.offline) return const Availability.no(kReasonOffline);

  switch (action) {
    case HomeAction.mapping:
      if (status.isNavigation) {
        return const Availability.no('移動モード中です。「移動する」の画面で移動モードを終了すると使えます');
      }
      return const Availability.yes();

    case HomeAction.editor:
      if (mapsLoaded && mapCount == 0) return const Availability.no(kReasonNoMaps);
      return const Availability.yes();

    case HomeAction.navigate:
      if (status.isMapping) {
        return const Availability.no('地図を作成中です。「地図を作る」の画面で保存するか、やめると使えます');
      }
      if (!status.robotOnline) return const Availability.no(kReasonRobotOffline);
      if (!status.isNavigation && mapsLoaded && mapCount == 0) {
        return const Availability.no(kReasonNoMaps);
      }
      return const Availability.yes();

    case HomeAction.charger:
      if (!status.robotOnline) return const Availability.no(kReasonRobotOffline);
      if (!status.isNavigation) {
        return const Availability.no('「移動する」で地図を選ぶと使えます');
      }
      if (!status.modeReady) return const Availability.no('準備中です。少しお待ちください');
      if (!status.localized) {
        return const Availability.no('現在地がまだ合っていません。「移動する」で合わせてください');
      }
      if (!hasCharger) {
        return const Availability.no('この地図に充電台がありません。「部屋を編集」で置いてください');
      }
      return const Availability.yes();

    case HomeAction.drive:
      if (!status.robotOnline) return const Availability.no(kReasonRobotOffline);
      if (status.mode == pb.Mode.MODE_REPLAY_MAPPING) {
        return const Availability.no('録画データから地図を作成中は動かせません');
      }
      if (!status.modeReady) return const Availability.no('切り替え中です。少しお待ちください');
      return const Availability.yes();

    case HomeAction.recordings:
    case HomeAction.maps:
      return const Availability.yes();
  }
}

/// How well the robot's data reaches the PC, in three steps; [unknown] when
/// it cannot be judged.
enum LinkQuality { good, fair, poor, unknown }

/// From this delay on the link is no longer called good: the picture on the
/// screen and the robot's answer to the stick lag noticeably.
const double kLinkDelayFelt = 0.5;

/// From this delay on the link is called weak: driving by hand is hard.
const double kLinkDelayBad = 1.5;

/// Judges the wireless link from two numbers of the status: `scan_rate`
/// (40 = every lidar message arrives) and `link_delay` (how much later than
/// usual the robot's newest data arrives; the server measures it without
/// comparing the clocks of the two computers). The worse of the two decides.
///
/// No lidar message at all while the robot is online says nothing about the
/// link (the lidar itself is silent; the server reports that as a warning),
/// so the verdict is then [LinkQuality.unknown].
LinkQuality linkQualityOf(pb.SystemStatus status) {
  final rate = status.scanRate;
  if (rate < 1 && status.robotOnline) return LinkQuality.unknown;
  final delay = status.linkDelay.isFinite ? status.linkDelay : 0.0;
  if (rate >= 28 && delay < kLinkDelayFelt) return LinkQuality.good;
  if (rate >= 12 && delay < kLinkDelayBad) return LinkQuality.fair;
  return LinkQuality.poor;
}
