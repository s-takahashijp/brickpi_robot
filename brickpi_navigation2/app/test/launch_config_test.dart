import 'package:brickpi_nav_app/src/platform/launch_config.dart';
import 'package:brickpi_nav_app/src/platform/session_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('by default the server is where the app was loaded from', () {
    final c = LaunchConfig.fromLocation(Uri.parse('http://192.168.1.20:8080/#/mapping'), MemorySessionStore());
    expect(c.demo, isFalse);
    expect(c.endpoint.toString(), 'http://192.168.1.20:8080');
    expect(c.endpointOverridden, isFalse);
  });

  test('default ports and https are kept', () {
    final c = LaunchConfig.fromLocation(Uri.parse('https://robot.local/index.html?x=1#/'), MemorySessionStore());
    expect(c.endpoint.toString(), 'https://robot.local');
    expect(c.endpoint.port, 443);
  });

  test('?demo=1 switches to the simulated robot', () {
    final store = MemorySessionStore();
    expect(LaunchConfig.fromLocation(Uri.parse('http://h:8080/?demo=1#/drive'), store).demo, isTrue);
    expect(LaunchConfig.fromLocation(Uri.parse('http://h:8080/?demo=true'), store).demo, isTrue);
    expect(LaunchConfig.fromLocation(Uri.parse('http://h:8080/?demo=0'), store).demo, isFalse);
    expect(LaunchConfig.fromLocation(Uri.parse('http://h:8080/?demo=false'), store).demo, isFalse);
    expect(LaunchConfig.fromLocation(Uri.parse('http://h:8080/'), store).demo, isFalse);
  });

  test('?demo=1&warn=1 lets the simulated robot report a warning', () {
    final store = MemorySessionStore();
    LaunchConfig at(String address) => LaunchConfig.fromLocation(Uri.parse(address), store);

    expect(at('http://h:8080/?demo=1').demoWarning, isFalse);
    expect(at('http://h:8080/?demo=1&warn=1#/drive').demoWarning, isTrue);
    expect(at('http://h:8080/?warn=true&demo=1').demoWarning, isTrue);
    expect(at('http://h:8080/?demo=1&warn=0').demoWarning, isFalse);
    expect(at('http://h:8080/?demo=1&warn=false').demoWarning, isFalse);
    // Without the demo there is nothing to simulate: a real server reports
    // its own warnings.
    expect(at('http://h:8080/?warn=1').demoWarning, isFalse);
    expect(at('http://h:8080/?demo=0&warn=1').demoWarning, isFalse);
  });

  test('?api= overrides the server and is remembered for the session', () {
    final store = MemorySessionStore();
    final first = LaunchConfig.fromLocation(Uri.parse('http://localhost:5000/?api=http://192.168.1.20:8080#/'), store);
    expect(first.endpoint.toString(), 'http://192.168.1.20:8080');
    expect(first.endpointOverridden, isTrue);

    // Reloaded without the parameter: still the chosen server.
    final second = LaunchConfig.fromLocation(Uri.parse('http://localhost:5000/#/maps'), store);
    expect(second.endpoint.toString(), 'http://192.168.1.20:8080');
    expect(second.endpointOverridden, isTrue);

    // An empty value forgets it.
    final third = LaunchConfig.fromLocation(Uri.parse('http://localhost:5000/?api='), store);
    expect(third.endpoint.toString(), 'http://localhost:5000');
    expect(third.endpointOverridden, isFalse);
    expect(store.read(LaunchConfig.storeKey), isNull);
  });

  test('the override may be given without a scheme, with a path or encoded', () {
    expect(LaunchConfig.parseEndpoint('192.168.1.20:8080').toString(), 'http://192.168.1.20:8080');
    expect(LaunchConfig.parseEndpoint(' https://pc.local:8443/some/path?x=1 ').toString(), 'https://pc.local:8443');
    final c = LaunchConfig.fromLocation(
      Uri.parse('http://localhost:5000/?api=http%3A%2F%2Fpc.local%3A8080&demo=0'),
      MemorySessionStore(),
    );
    expect(c.endpoint.toString(), 'http://pc.local:8080');
  });

  test('nonsense is ignored', () {
    expect(LaunchConfig.parseEndpoint(''), isNull);
    expect(LaunchConfig.parseEndpoint('ftp://host'), isNull);
    expect(LaunchConfig.parseEndpoint('javascript:alert(1)'), isNull);
    final c = LaunchConfig.fromLocation(Uri.parse('http://h:8080/?api=ftp://x'), MemorySessionStore());
    expect(c.endpoint.toString(), 'http://h:8080');
    expect(c.endpointOverridden, isFalse);
  });
}
