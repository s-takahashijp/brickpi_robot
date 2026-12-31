import 'package:brickpi_nav_app/src/routes.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/harness.dart';

/// Every screen is opened at the two sizes the app must work at. A layout
/// that does not fit (overflow) or any other error while building fails the
/// test.
void main() {
  setUpAll(loadAppFonts);

  final routes = <String, String>{
    Routes.home: 'brickpi_navigation2',
    Routes.mapping: '地図を作る',
    Routes.editorFor('わが家'): '部屋を編集: わが家',
    Routes.navigate: '移動する',
    Routes.drive: '手動で動かす',
    Routes.recordings: '録画データ',
    Routes.maps: '地図の管理',
  };

  for (final size in const [phone, desktop]) {
    for (final entry in routes.entries) {
      testWidgets('${entry.value} at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
        final fake = newFake();
        await pumpApp(tester, fake, route: entry.key, size: size, demo: true);
        await settle(tester, const Duration(seconds: 1));
        expect(find.text(entry.value), findsWidgets);
        expect(find.text('緊急停止'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await closeApp(tester);
      });
    }
  }
}
