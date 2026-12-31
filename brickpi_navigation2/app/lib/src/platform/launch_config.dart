import 'session_store.dart';

/// How the app was started, read from the address in the browser.
///
///  * `?demo=1`: use the simulated robot instead of a server.
///  * `?demo=1&warn=1`: the simulated robot's lidar is switched off, to see
///    how warnings of the server look.
///  * `?api=http://host:port`: talk to this server instead of the one the app
///    was loaded from. The choice is remembered until the tab is closed;
///    `?api=` (empty) forgets it.
class LaunchConfig {
  const LaunchConfig({
    required this.demo,
    required this.endpoint,
    this.endpointOverridden = false,
    this.demoWarning = false,
  });

  /// Reads the configuration from [location] (normally `Uri.base`).
  factory LaunchConfig.fromLocation(Uri location, SessionStore store) {
    final query = location.queryParameters;
    bool flag(String name) {
      final value = query[name]?.toLowerCase();
      return value != null && value != '0' && value != 'false';
    }

    final demo = flag('demo');

    Uri? override;
    if (query.containsKey('api')) {
      override = parseEndpoint(query['api'] ?? '');
      store.write(storeKey, override?.toString());
    } else {
      override = parseEndpoint(store.read(storeKey) ?? '');
    }

    return LaunchConfig(
      demo: demo,
      endpoint: override ?? originOf(location),
      endpointOverridden: override != null,
      demoWarning: demo && flag('warn'),
    );
  }

  static const String storeKey = 'brickpi_nav.api';

  /// True: the simulated robot is used and no server is contacted.
  final bool demo;

  /// Scheme, host and port of the server (gRPC-Web and static files).
  final Uri endpoint;

  /// Whether [endpoint] comes from `?api=` and not from the page's address.
  final bool endpointOverridden;

  /// Demo only: the simulated robot reports a warning (its lidar is off).
  final bool demoWarning;

  /// Scheme, host and port of [location], without path, query and fragment.
  static Uri originOf(Uri location) => Uri(
    scheme: location.scheme.isEmpty ? 'http' : location.scheme,
    host: location.host.isEmpty ? 'localhost' : location.host,
    port: location.hasPort ? location.port : null,
  );

  /// Accepts `http://host:port` and `https://host:port` (a bare `host:port`
  /// is read as http). Returns null for anything else.
  static Uri? parseEndpoint(String text) {
    var t = text.trim();
    if (t.isEmpty) return null;
    if (!t.contains('://')) t = 'http://$t';
    final uri = Uri.tryParse(t);
    if (uri == null || uri.host.isEmpty) return null;
    if (uri.scheme != 'http' && uri.scheme != 'https') return null;
    return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null);
  }
}
