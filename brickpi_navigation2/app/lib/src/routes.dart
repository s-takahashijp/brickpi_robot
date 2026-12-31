/// The addresses of the screens (the part after `#` in the browser).
abstract final class Routes {
  static const String home = '/';
  static const String mapping = '/mapping';
  static const String editor = '/editor';
  static const String navigate = '/navigate';
  static const String drive = '/drive';
  static const String recordings = '/recordings';
  static const String maps = '/maps';
  static const String cleanup = '/cleanup';

  /// The editor opened on the map [mapName].
  static String editorFor(String mapName) => Uri(path: editor, queryParameters: {'map': mapName}).toString();

  /// The clean-up tool ("地図の掃除") opened on the map [mapName].
  static String cleanupFor(String mapName) => Uri(path: cleanup, queryParameters: {'map': mapName}).toString();
}
