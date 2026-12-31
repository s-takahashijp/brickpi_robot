import 'package:fixnum/fixnum.dart';

import '../generated/nav.pb.dart' as pb;
import '../state/availability.dart';

String _two(int v) => v.toString().padLeft(2, '0');

/// 75 s -> "1:15", 3723 s -> "1:02:03".
String formatClock(double seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.floor() : 0;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  return h > 0 ? '$h:${_two(m)}:${_two(s)}' : '$m:${_two(s)}';
}

/// 75 s -> "1分15秒", 40 s -> "40秒", 3723 s -> "1時間2分".
String formatDurationWords(double seconds) {
  final total = seconds.isFinite && seconds > 0 ? seconds.round() : 0;
  final h = total ~/ 3600;
  final m = (total % 3600) ~/ 60;
  final s = total % 60;
  if (h > 0) return '$h時間$m分';
  if (m > 0) return '$m分$s秒';
  return '$s秒';
}

/// 1536 -> "1.5 KB", 7400000 -> "7.1 MB".
String formatBytes(Int64 bytes) {
  final b = bytes.toDouble();
  if (b < 1024) return '${b.round()} B';
  if (b < 1024 * 1024) return '${(b / 1024).toStringAsFixed(1)} KB';
  if (b < 1024 * 1024 * 1024) return '${(b / 1024 / 1024).toStringAsFixed(1)} MB';
  return '${(b / 1024 / 1024 / 1024).toStringAsFixed(2)} GB';
}

/// Unix seconds -> "2026/12/29 13:05" in the device's time zone.
String formatDateTime(Int64 unixSeconds) {
  if (unixSeconds <= 0) return '日時不明';
  final t = DateTime.fromMillisecondsSinceEpoch(unixSeconds.toInt() * 1000);
  return '${t.year}/${_two(t.month)}/${_two(t.day)} ${_two(t.hour)}:${_two(t.minute)}';
}

/// 0.42 -> "42 cm", 2.345 -> "2.3 m".
String formatDistance(double meters) {
  final m = meters.isFinite && meters > 0 ? meters : 0.0;
  if (m < 1) return '${(m * 100).round()} cm';
  return '${m.toStringAsFixed(1)} m';
}

/// Size of a map: "6.0 m × 4.0 m".
String formatMapSize(pb.MapInfo info) {
  final w = info.width * info.resolution;
  final h = info.height * info.resolution;
  return '${w.toStringAsFixed(1)} m × ${h.toStringAsFixed(1)} m';
}

/// What the server is doing, in plain words.
String modeLabel(pb.SystemStatus status) {
  switch (status.mode) {
    case pb.Mode.MODE_IDLE:
      return '待機中';
    case pb.Mode.MODE_MAPPING:
      return '地図を作成中';
    case pb.Mode.MODE_REPLAY_MAPPING:
      return '録画データから地図を作成中';
    case pb.Mode.MODE_NAVIGATION:
      return status.activeMap.isEmpty ? '移動モード' : '移動モード(${status.activeMap})';
    default:
      return '状態を確認中';
  }
}

String linkQualityLabel(LinkQuality q) => switch (q) {
  LinkQuality.good => '良好',
  LinkQuality.fair => 'やや弱い(使えます)',
  LinkQuality.poor => '弱い(動きが遅れることがあります)',
  LinkQuality.unknown => '判定できません',
};

String placeKindLabel(pb.PlaceKind kind) => switch (kind) {
  pb.PlaceKind.PLACE_WAYPOINT => '行き先',
  pb.PlaceKind.PLACE_FURNITURE => '家具',
  pb.PlaceKind.PLACE_CHARGER => '充電台',
  pb.PlaceKind.PLACE_NO_GO => '立入禁止',
  _ => '場所',
};
