import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/state/availability.dart';
import 'package:brickpi_nav_app/src/state/robot_session.dart';
import 'package:brickpi_nav_app/src/widgets/format.dart';
import 'package:fixnum/fixnum.dart';
import 'package:flutter_test/flutter_test.dart';

pb.SystemStatus _status({
  pb.Mode mode = pb.Mode.MODE_IDLE,
  bool ready = true,
  bool robot = true,
  bool localized = false,
  String map = '',
}) => pb.SystemStatus(mode: mode, modeReady: ready, robotOnline: robot, localized: localized, activeMap: map);

Availability _of(
  HomeAction a,
  pb.SystemStatus s, {
  LinkState link = LinkState.online,
  int maps = 1,
  bool charger = true,
  bool mapsLoaded = true,
}) => availabilityOf(a, link: link, status: s, mapsLoaded: mapsLoaded, mapCount: maps, hasCharger: charger);

void main() {
  test('nothing works without the server, and the reason says so', () {
    for (final a in HomeAction.values) {
      final offline = _of(a, _status(), link: LinkState.offline);
      expect(offline.enabled, isFalse, reason: '$a');
      expect(offline.reason, 'サーバーに接続できません');
      final connecting = _of(a, _status(), link: LinkState.connecting);
      expect(connecting.enabled, isFalse);
      expect(connecting.reason, contains('接続しています'));
    }
  });

  test('idle with a map and a robot: everything but the charger', () {
    final s = _status();
    for (final a in HomeAction.values) {
      expect(_of(a, s).enabled, a != HomeAction.charger, reason: '$a');
    }
    expect(_of(HomeAction.charger, s).reason, contains('移動する'));
  });

  test('without maps: editing and moving explain what to do first', () {
    final s = _status();
    expect(_of(HomeAction.editor, s, maps: 0).reason, contains('地図を作る'));
    expect(_of(HomeAction.navigate, s, maps: 0).reason, contains('地図を作る'));
    expect(_of(HomeAction.mapping, s, maps: 0).enabled, isTrue);
    expect(_of(HomeAction.maps, s, maps: 0).enabled, isTrue);
    // As long as the list has not been loaded nothing is claimed about it.
    expect(_of(HomeAction.editor, s, maps: 0, mapsLoaded: false).enabled, isTrue);
  });

  test('robot switched off: no driving and no moving, but editing still works', () {
    final s = _status(robot: false);
    expect(_of(HomeAction.drive, s).enabled, isFalse);
    expect(_of(HomeAction.drive, s).reason, contains('ロボットが応答していません'));
    expect(_of(HomeAction.navigate, s).enabled, isFalse);
    expect(_of(HomeAction.charger, s).enabled, isFalse);
    expect(_of(HomeAction.editor, s).enabled, isTrue);
    expect(_of(HomeAction.recordings, s).enabled, isTrue);
    expect(_of(HomeAction.mapping, s).enabled, isTrue); // from a recording
  });

  test('the two big modes exclude each other', () {
    final mapping = _status(mode: pb.Mode.MODE_MAPPING);
    expect(_of(HomeAction.navigate, mapping).enabled, isFalse);
    expect(_of(HomeAction.navigate, mapping).reason, contains('地図を作成中'));
    expect(_of(HomeAction.mapping, mapping).enabled, isTrue);
    final nav = _status(mode: pb.Mode.MODE_NAVIGATION, map: 'm', localized: true);
    expect(_of(HomeAction.mapping, nav).enabled, isFalse);
    expect(_of(HomeAction.mapping, nav).reason, contains('移動モード'));
    expect(_of(HomeAction.navigate, nav).enabled, isTrue);
  });

  test('no driving while a recording is replayed or the mode switches', () {
    expect(_of(HomeAction.drive, _status(mode: pb.Mode.MODE_REPLAY_MAPPING)).enabled, isFalse);
    expect(_of(HomeAction.drive, _status(mode: pb.Mode.MODE_MAPPING, ready: false)).reason, contains('切り替え中'));
    expect(_of(HomeAction.drive, _status(mode: pb.Mode.MODE_MAPPING)).enabled, isTrue);
    expect(_of(HomeAction.drive, _status(mode: pb.Mode.MODE_NAVIGATION)).enabled, isTrue);
  });

  test('return to charger: each missing condition has its own reason', () {
    final nav = _status(mode: pb.Mode.MODE_NAVIGATION, map: 'm', localized: true);
    expect(_of(HomeAction.charger, nav).enabled, isTrue);
    expect(_of(HomeAction.charger, nav, charger: false).reason, contains('充電台がありません'));
    expect(_of(HomeAction.charger, _status(mode: pb.Mode.MODE_NAVIGATION, map: 'm')).reason, contains('現在地'));
    expect(
      _of(HomeAction.charger, _status(mode: pb.Mode.MODE_NAVIGATION, map: 'm', ready: false)).reason,
      contains('準備中'),
    );
  });

  test('link quality in three steps from the lidar message rate', () {
    expect(linkQualityOf(pb.SystemStatus(scanRate: 40)), LinkQuality.good);
    expect(linkQualityOf(pb.SystemStatus(scanRate: 28)), LinkQuality.good);
    expect(linkQualityOf(pb.SystemStatus(scanRate: 20)), LinkQuality.fair);
    expect(linkQualityOf(pb.SystemStatus(scanRate: 12)), LinkQuality.fair);
    expect(linkQualityOf(pb.SystemStatus(scanRate: 5)), LinkQuality.poor);
  });

  test('data that arrives late makes the link worse, however complete it is', () {
    pb.SystemStatus late(double delay, {double rate = 40}) =>
        pb.SystemStatus(scanRate: rate, linkDelay: delay, robotOnline: true);
    expect(linkQualityOf(late(0)), LinkQuality.good);
    expect(linkQualityOf(late(0.49)), LinkQuality.good);
    // Seen with the real robot: every message arrives, 0.8 s later than usual.
    expect(linkQualityOf(late(0.5)), LinkQuality.fair);
    expect(linkQualityOf(late(0.8)), LinkQuality.fair);
    expect(linkQualityOf(late(1.49)), LinkQuality.fair);
    expect(linkQualityOf(late(1.5)), LinkQuality.poor);
    expect(linkQualityOf(late(3, rate: 38)), LinkQuality.poor);
    // The worse of the two numbers decides.
    expect(linkQualityOf(late(0.1, rate: 20)), LinkQuality.fair);
    expect(linkQualityOf(late(0.8, rate: 20)), LinkQuality.fair);
    expect(linkQualityOf(late(2, rate: 20)), LinkQuality.poor);
    expect(linkQualityOf(late(0.1, rate: 5)), LinkQuality.poor);
    // A silent lidar still says nothing, and nonsense is not taken as a delay.
    expect(linkQualityOf(late(5, rate: 0)), LinkQuality.unknown);
    expect(linkQualityOf(late(double.nan)), LinkQuality.good);
    expect(kLinkDelayFelt, lessThan(kLinkDelayBad));
  });

  test('a silent lidar says nothing about the link', () {
    // The robot answers but no lidar message arrives: the lidar is off (the
    // server reports that as a warning), so the link is not called weak.
    expect(linkQualityOf(pb.SystemStatus(scanRate: 0, robotOnline: true)), LinkQuality.unknown);
    expect(linkQualityOf(pb.SystemStatus(scanRate: 0.5, robotOnline: true)), LinkQuality.unknown);
    // A few messages do arrive: that is a weak link.
    expect(linkQualityOf(pb.SystemStatus(scanRate: 1, robotOnline: true)), LinkQuality.poor);
    expect(linkQualityOf(pb.SystemStatus(scanRate: 5, robotOnline: true)), LinkQuality.poor);
    // The whole robot is silent.
    expect(linkQualityOf(pb.SystemStatus(scanRate: 0, robotOnline: false)), LinkQuality.poor);
  });

  test('every link quality has its own plain words', () {
    final labels = {for (final q in LinkQuality.values) q: linkQualityLabel(q)};
    expect(labels[LinkQuality.good], '良好');
    expect(labels[LinkQuality.fair], contains('やや弱い'));
    expect(labels[LinkQuality.poor], contains('弱い'));
    expect(labels[LinkQuality.unknown], '判定できません');
    expect(labels.values.toSet(), hasLength(LinkQuality.values.length));
  });

  group('formatting', () {
    test('durations', () {
      expect(formatClock(0), '0:00');
      expect(formatClock(75.9), '1:15');
      expect(formatClock(3723), '1:02:03');
      expect(formatClock(-3), '0:00');
      expect(formatDurationWords(40), '40秒');
      expect(formatDurationWords(75), '1分15秒');
      expect(formatDurationWords(3723), '1時間2分');
    });

    test('sizes and distances', () {
      expect(formatBytes(Int64(512)), '512 B');
      expect(formatBytes(Int64(1536)), '1.5 KB');
      expect(formatBytes(Int64(7400000)), '7.1 MB');
      expect(formatBytes(Int64(3) * Int64(1024 * 1024 * 1024)), '3.00 GB');
      expect(formatDistance(0.42), '42 cm');
      expect(formatDistance(2.345), '2.3 m');
      expect(formatDistance(-1), '0 cm');
      expect(formatMapSize(pb.MapInfo(width: 140, height: 100, resolution: 0.05)), '7.0 m × 5.0 m');
    });

    test('dates', () {
      final t = DateTime(2026, 12, 29, 13, 5).millisecondsSinceEpoch ~/ 1000;
      expect(formatDateTime(Int64(t)), '2026/12/29 13:05');
      expect(formatDateTime(Int64.ZERO), '日時不明');
    });

    test('mode names are plain words', () {
      expect(modeLabel(pb.SystemStatus(mode: pb.Mode.MODE_IDLE)), '待機中');
      expect(modeLabel(pb.SystemStatus(mode: pb.Mode.MODE_NAVIGATION, activeMap: 'わが家')), '移動モード(わが家)');
      expect(modeLabel(pb.SystemStatus()), '状態を確認中');
    });
  });
}
