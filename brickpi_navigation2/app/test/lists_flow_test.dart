import 'package:brickpi_nav_app/src/api/fake/fake_robot_api.dart';
import 'package:brickpi_nav_app/src/generated/nav.pb.dart' as pb;
import 'package:brickpi_nav_app/src/routes.dart';
import 'package:brickpi_nav_app/src/widgets/app_frame.dart';
import 'package:brickpi_nav_app/src/widgets/joystick.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/harness.dart';

const _map = FakeRobotApi.demoMapName;

/// The home screen and the two list screens (録画データ, 地図の管理) against
/// the simulated server.
void main() {
  setUpAll(loadAppFonts);

  Finder button(String label) => find.ancestor(of: find.text(label), matching: find.bySubtype<ButtonStyleButton>());
  Finder inDialog(String text) => find.descendant(of: find.byType(AlertDialog), matching: find.text(text));
  Finder dialogButton(String label) => find.descendant(of: find.byType(AlertDialog), matching: button(label));

  bool enabled(WidgetTester tester, Finder buttonFinder) =>
      tester.widget<ButtonStyleButton>(buttonFinder).onPressed != null;

  /// The home tile with [title]: the tappable area around the title.
  Finder tile(String title) => find.ancestor(of: find.text(title), matching: find.byType(InkWell)).first;

  bool tileEnabled(WidgetTester tester, String title) => tester.widget<InkWell>(tile(title)).onTap != null;

  Future<void> goBack(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await settle(tester, const Duration(milliseconds: 500));
  }

  const actions = ['地図を作る', '部屋を編集', '移動する', '充電台に戻る', '手動で動かす', '録画データ', '地図の管理'];

  group('home', () {
    for (final size in const [phone, desktop]) {
      testWidgets('the state at a glance and the seven main actions (${size.width.toInt()} wide)', (tester) async {
        final spy = SpyApi(newFake());
        await pumpApp(tester, spy, size: size);
        await settle(tester, const Duration(seconds: 1));

        expect(find.text('brickpi_navigation2'), findsOneWidget);
        // The state in plain words.
        expect(find.text('オンライン'), findsWidgets);
        expect(find.text('待機中'), findsWidgets);
        expect(find.text('通信の状態'), findsOneWidget);
        expect(find.text('良好'), findsOneWidget);
        expect(find.textContaining('届いているデータ 約'), findsOneWidget);
        expect(find.text('使用中の地図'), findsOneWidget);
        expect(find.text('なし'), findsOneWidget);

        for (final title in actions) {
          expect(find.text(title), findsOneWidget, reason: title);
          expect(tileEnabled(tester, title), title != '充電台に戻る', reason: title);
        }
        // The one that cannot work now says why, and a tap does nothing.
        expect(find.text('「移動する」で地図を選ぶと使えます'), findsOneWidget);
        await tester.ensureVisible(find.text('充電台に戻る'));
        await tester.tap(find.text('充電台に戻る'));
        await settle(tester);
        expect(spy.of('returnToCharger'), isEmpty);
        expect(find.text('brickpi_navigation2'), findsOneWidget);
        expect(find.textContaining('保存した地図(1件)'), findsOneWidget);

        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }

    testWidgets('data that arrives late is not called a good link', (tester) async {
      // Every lidar message arrives, but about 0.8 s later than usual.
      final fake = newFake();
      fake.extraLinkDelay = 0.72;
      await pumpApp(tester, SpyApi(fake));
      await settle(tester, const Duration(seconds: 1));

      expect(find.text('通信の状態'), findsOneWidget);
      expect(find.text('良好'), findsNothing);
      expect(find.textContaining('やや弱い'), findsOneWidget);
      expect(find.textContaining('、遅れ 約0.8秒'), findsOneWidget);
      await closeApp(tester);
    });

    testWidgets('every action opens its screen', (tester) async {
      await pumpApp(tester, newFake(), size: desktop);
      await settle(tester, const Duration(seconds: 1));
      final opens = <String, Finder>{
        '地図を作る': find.text('ロボットを動かして作る'),
        '部屋を編集': find.text('部屋を編集: $_map'),
        '移動する': find.text('どの地図で移動しますか?'),
        '手動で動かす': find.byType(Joystick),
        '録画データ': find.text('リビング一周'),
        '地図の管理': button('使う'),
      };
      for (final entry in opens.entries) {
        await tester.tap(find.text(entry.key));
        await pumpUntilFound(tester, entry.value);
        expect(find.text('緊急停止'), findsOneWidget, reason: entry.key);
        await goBack(tester);
        expect(find.text('brickpi_navigation2'), findsOneWidget, reason: 'back from ${entry.key}');
      }
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a robot that does not respond: what still works, and why the rest does not', (tester) async {
      final fake = newFake(lidarSilent: true)..robotOnline = false;
      await pumpApp(tester, fake, size: phone);
      await settle(tester, const Duration(seconds: 2));

      expect(find.text('応答なし'), findsWidgets, reason: 'status bar and home card');
      expect(find.text('オンライン'), findsNothing);
      expect(find.text('ロボットの電源とWi-Fiを確認してください'), findsOneWidget);
      // The server reports warnings only while the robot is online.
      expect(tester.getSize(find.byType(WarningStrip)).height, 0);

      const needRobot = ['移動する', '充電台に戻る', '手動で動かす'];
      for (final title in actions) {
        expect(tileEnabled(tester, title), !needRobot.contains(title), reason: title);
      }
      expect(find.text('ロボットが応答していません。電源と Wi-Fi を確認してください'), findsNWidgets(3));

      // It comes back: everything as usual, and the warning of its lidar
      // appears.
      fake.robotOnline = true;
      await settle(tester, const Duration(seconds: 2));
      expect(find.text('応答なし'), findsNothing);
      expect(find.text('オンライン'), findsWidgets);
      expect(tileEnabled(tester, '手動で動かす'), isTrue);
      expect(tester.getSize(find.byType(WarningStrip)).height, greaterThan(0));

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('without the server every action says so', (tester) async {
      final fake = newFake()..reachable = false;
      await pumpApp(tester, fake, size: phone);
      await settle(tester, const Duration(seconds: 2));
      for (final title in actions) {
        expect(tileEnabled(tester, title), isFalse, reason: title);
      }
      // Seven tiles, the state card and the banner.
      expect(find.text('サーバーに接続できません'), findsAtLeastNWidgets(8));
      expect(find.textContaining('パソコンでサーバーが動いているか'), findsOneWidget);

      fake.reachable = true;
      await settle(tester, const Duration(seconds: 11));
      expect(tileEnabled(tester, '地図を作る'), isTrue);
      expect(find.text('オンライン'), findsWidgets);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a running recording and the mode show on the tiles', (tester) async {
      final fake = newFake();
      await pumpApp(tester, fake, size: phone);
      fake.startRecording(name: 'テスト').ignore();
      fake.startMapping().ignore();
      await settle(tester, const Duration(seconds: 2));
      expect(find.textContaining('録画中(0:0'), findsOneWidget);
      expect(find.text('作成中です。押すと続きを開きます'), findsOneWidget);
      // Moving on a map is not possible while a map is being made.
      expect(tileEnabled(tester, '移動する'), isFalse);
      expect(find.textContaining('地図を作成中です。'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('recordings', () {
    testWidgets('list, start with a name, stop, delete', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.recordings, size: phone);
      await pumpUntilFound(tester, find.text('リビング一周'));

      // Name, date, length and size of each.
      expect(find.text('2026-12-20_10-15-00'), findsOneWidget);
      expect(find.textContaining('長さ 40秒'), findsOneWidget);
      expect(find.textContaining('長さ 1分35秒'), findsOneWidget);
      expect(find.textContaining(RegExp(r'長さ 40秒 ・ [0-9.]+ (KB|MB)')), findsOneWidget);
      expect(find.textContaining(RegExp(r'^20\d\d/\d\d/\d\d \d\d:\d\d ・ 長さ')), findsNWidgets(2));
      expect(button('この録画から地図を作る'), findsNWidgets(2));

      // Start: the name is optional.
      await tester.tap(button('録画を始める'));
      await settle(tester);
      expect(inDialog('名前をつけられます。空のままなら、日付と時刻が名前になります。'), findsOneWidget);
      expect(spy.of('startRecording'), isEmpty);
      await tester.enterText(find.byType(TextField), ' 寝室まで ');
      await tester.tap(dialogButton('録画を始める'));
      await settle(tester, const Duration(milliseconds: 1500));
      expect(spy.of('startRecording').single.args, ['寝室まで']);

      // While it runs: always visible in the status bar, and on this screen
      // with its length; the list shows it as not usable yet.
      expect(find.descendant(of: find.byType(StatusBar), matching: find.textContaining('録画中')), findsOneWidget);
      expect(find.textContaining('録画中: 寝室まで('), findsOneWidget);
      expect(find.textContaining('録画を止める('), findsOneWidget);
      expect(find.text('録画中です。止めると使えるようになります'), findsOneWidget);
      expect(button('この録画から地図を作る'), findsNWidgets(2));

      await settle(tester, const Duration(seconds: 3));
      await tester.tap(find.textContaining('録画を止める('));
      await settle(tester, const Duration(milliseconds: 800));
      expect(spy.of('stopRecording'), hasLength(1));
      // The server's own sentence is shown as it is.
      expect(find.text('録画データ「寝室まで」を保存しました'), findsOneWidget);
      expect(find.textContaining('録画中'), findsNothing);
      expect(find.text('寝室まで'), findsOneWidget);
      expect(button('この録画から地図を作る'), findsNWidgets(3));
      expect(button('録画を始める'), findsOneWidget);

      // Delete: asks first, and "やめる" keeps it.
      final delete = find.descendant(
        of: find.ancestor(of: find.text('寝室まで'), matching: find.byType(Card)),
        matching: button('削除'),
      );
      await tester.ensureVisible(delete);
      await tester.tap(delete);
      await settle(tester);
      expect(find.text('録画データを削除しますか?'), findsOneWidget);
      expect(find.text('「寝室まで」を削除します。元には戻せません。'), findsOneWidget);
      await tester.tap(inDialog('やめる'));
      await settle(tester);
      expect(spy.of('deleteRecording'), isEmpty);
      expect(find.text('寝室まで'), findsOneWidget);

      await tester.tap(delete);
      await settle(tester);
      await tester.tap(inDialog('削除する'));
      await settle(tester, const Duration(milliseconds: 800));
      expect(spy.of('deleteRecording').single.args, ['寝室まで']);
      expect(find.text('寝室まで'), findsNothing);
      expect(button('この録画から地図を作る'), findsNWidgets(2));

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('without a name the date and time become the name', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.recordings, size: desktop);
      await pumpUntilFound(tester, find.text('リビング一周'));
      await tester.tap(button('録画を始める'));
      await settle(tester);
      await tester.tap(dialogButton('録画を始める'));
      await settle(tester, const Duration(milliseconds: 1500));
      expect(spy.of('startRecording').single.args, ['']);
      // The simulated server's clock says 2026-12-29 12:00:00.
      expect(find.textContaining('録画中: 2026-12-29_12-00-00('), findsOneWidget);

      // Giving up in the dialog starts nothing.
      await tester.tap(find.textContaining('録画を止める('));
      await settle(tester, const Duration(milliseconds: 800));
      await tester.tap(button('録画を始める'));
      await settle(tester);
      await tester.tap(inDialog('やめる'));
      await settle(tester);
      expect(spy.of('startRecording'), hasLength(1));

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('"この録画から地図を作る" starts mapping from that recording', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.recordings, size: phone);
      await pumpUntilFound(tester, find.text('リビング一周'));
      final make = find.descendant(
        of: find.ancestor(of: find.text('リビング一周'), matching: find.byType(Card)),
        matching: button('この録画から地図を作る'),
      );
      await tester.tap(make);
      await settle(tester, const Duration(seconds: 2));
      expect(spy.of('startMapping').single.args, ['リビング一周']);
      expect((spy.inner as FakeRobotApi).mode, pb.Mode.MODE_REPLAY_MAPPING);
      // The mapping screen shows the progress, without a joystick.
      expect(find.text('地図を作る'), findsWidgets);
      expect(find.textContaining('リビング一周'), findsWidgets);
      expect(find.byType(Joystick), findsNothing);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('while the robot is busy no map can be made from a recording', (tester) async {
      final fake = newFake();
      fake.startNavigation(_map).ignore();
      await tester.pump(const Duration(seconds: 1));
      await pumpApp(tester, fake, route: Routes.recordings, size: phone);
      await pumpUntilFound(tester, find.text('リビング一周'));
      expect(find.text('「この録画から地図を作る」は、待機中のときに使えます(いま: 移動モード($_map))'), findsOneWidget);
      for (final b in button('この録画から地図を作る').evaluate()) {
        expect((b.widget as ButtonStyleButton).onPressed, isNull);
      }
      // Recording itself is possible in every mode.
      expect(enabled(tester, button('録画を始める')), isTrue);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('an empty list says how to get a recording', (tester) async {
      final fake = FakeRobotApi(switchTime: const Duration(milliseconds: 400), withDemoContent: false);
      await pumpApp(tester, fake, route: Routes.recordings, size: phone);
      await pumpUntilFound(tester, find.text('録画データはまだありません'));
      expect(button('録画を始める'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });

  group('maps', () {
    testWidgets('what is known about a map; rename; delete', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.maps, size: phone);
      await pumpUntilFound(tester, find.text(_map));

      expect(find.textContaining(RegExp(r'^20\d\d/\d\d/\d\d \d\d:\d\d 作成$')), findsOneWidget);
      expect(find.textContaining(RegExp(r'^広さ [0-9.]+ m × [0-9.]+ m$')), findsOneWidget);
      expect(find.text('家具・場所 10件 ・ ルート 1件'), findsOneWidget);
      expect(find.text('使用中'), findsNothing);
      for (final label in ['使う', '編集', '名前を変える', '削除']) {
        expect(enabled(tester, button(label)), isTrue, reason: label);
      }

      // Rename.
      await tester.tap(button('名前を変える'));
      await settle(tester);
      expect(inDialog('地図の名前を変える'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, _map);
      await tester.enterText(find.byType(TextField), 'リビングと寝室');
      await tester.tap(inDialog('変更する'));
      await settle(tester, const Duration(milliseconds: 800));
      expect(spy.of('renameMap').single.args, [_map, 'リビングと寝室']);
      expect(find.text('名前を変更しました'), findsOneWidget);
      expect(find.text('リビングと寝室'), findsOneWidget);
      expect(find.text(_map), findsNothing);
      expect(find.text('家具・場所 10件 ・ ルート 1件'), findsOneWidget, reason: 'the room went along');

      // The same name again changes nothing and asks nothing of the server.
      await tester.tap(button('名前を変える'));
      await settle(tester);
      await tester.tap(inDialog('変更する'));
      await settle(tester);
      expect(spy.of('renameMap'), hasLength(1));

      // Delete: asks first and says what goes with it.
      await tester.tap(button('削除'));
      await settle(tester);
      expect(find.text('地図を削除しますか?'), findsOneWidget);
      expect(find.textContaining('「リビングと寝室」と、その地図に置いた家具・行き先・ルートをすべて削除します'), findsOneWidget);
      await tester.tap(inDialog('やめる'));
      await settle(tester);
      expect(spy.of('deleteMap'), isEmpty);
      await tester.tap(button('削除'));
      await settle(tester);
      await tester.tap(inDialog('削除する'));
      await settle(tester, const Duration(milliseconds: 800));
      expect(spy.of('deleteMap').single.args, ['リビングと寝室']);
      expect(find.text('地図はまだありません'), findsOneWidget);
      expect(button('地図を作る'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('"使う" switches to moving on that map, "編集" opens its room', (tester) async {
      final spy = SpyApi(newFake());
      await pumpApp(tester, spy, route: Routes.maps, size: desktop);
      await pumpUntilFound(tester, find.text(_map));

      await tester.tap(button('編集'));
      await pumpUntilFound(tester, find.text('置いてあるもの(10)'));
      expect(find.text('部屋を編集: $_map'), findsOneWidget);
      expect(spy.of('startNavigation'), isEmpty, reason: 'editing needs no robot');
      await goBack(tester);

      await tester.tap(button('使う'));
      await pumpUntilFound(tester, find.text('ここに合わせる'));
      expect(spy.of('startNavigation').single.args, [_map]);
      expect((spy.inner as FakeRobotApi).mode, pb.Mode.MODE_NAVIGATION);

      // Back in the list it is marked as the one in use; the server does not
      // let it go, and says so in its own words.
      await goBack(tester);
      await settle(tester, const Duration(seconds: 1));
      expect(find.text('使用中'), findsOneWidget);
      expect(button('移動画面を開く'), findsOneWidget);
      expect(button('使う'), findsNothing);
      await tester.tap(button('削除'));
      await settle(tester);
      await tester.tap(inDialog('削除する'));
      await settle(tester, const Duration(milliseconds: 800));
      expect(find.text('使用中の地図は削除できません。先に移動モードを終了してください'), findsOneWidget);
      expect(find.text(_map), findsOneWidget);

      await tester.tap(button('名前を変える'));
      await settle(tester);
      await tester.enterText(find.byType(TextField), '別の名前');
      await tester.tap(inDialog('変更する'));
      await settle(tester, const Duration(milliseconds: 800));
      expect(find.text('使用中の地図の名前は変えられません。先に移動モードを終了してください'), findsOneWidget);
      expect(find.text(_map), findsOneWidget);

      // "移動画面を開く" goes there without asking the server again.
      await tester.tap(button('移動画面を開く'));
      await pumpUntilFound(tester, find.text('ここに合わせる'));
      expect(spy.of('startNavigation'), hasLength(1));

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('while a map is being made, "使う" says why it cannot be used', (tester) async {
      final fake = newFake();
      fake.startMapping().ignore();
      await tester.pump(const Duration(seconds: 1));
      await pumpApp(tester, fake, route: Routes.maps, size: phone);
      await pumpUntilFound(tester, find.text(_map));
      expect(find.textContaining('「使う」はいま使えません: 地図を作成中です。'), findsOneWidget);
      expect(enabled(tester, button('使う')), isFalse);
      expect(enabled(tester, button('編集')), isTrue);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });

    testWidgets('a name that is taken is refused in the server\'s words', (tester) async {
      final fake = newFake();
      fake.startMapping(recording: 'リビング一周').ignore();
      await tester.pump(const Duration(seconds: 1));
      fake.finishMapping('2階').ignore();
      await tester.pump(const Duration(seconds: 1));

      final spy = SpyApi(fake);
      await pumpApp(tester, spy, route: Routes.maps, size: phone);
      await pumpUntilFound(tester, find.text('2階'));
      expect(find.text(_map), findsOneWidget);
      expect(find.text('家具・場所 0件 ・ ルート 0件'), findsOneWidget);

      final rename = find.descendant(
        of: find.ancestor(of: find.text('2階'), matching: find.byType(Card)),
        matching: button('名前を変える'),
      );
      await tester.ensureVisible(rename);
      await tester.tap(rename);
      await settle(tester);
      await tester.enterText(find.byType(TextField), _map);
      await tester.tap(inDialog('変更する'));
      await settle(tester, const Duration(milliseconds: 800));
      expect(spy.of('renameMap').single.args, ['2階', _map]);
      expect(find.text('「$_map」という地図はすでにあります'), findsOneWidget);
      expect(find.text('2階'), findsOneWidget);

      expect(tester.takeException(), isNull);
      await closeApp(tester);
    });
  });
}
