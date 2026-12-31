/// Opens the connection to the navigation server.
///
/// In the browser this is gRPC-Web over XMLHttpRequest
/// (`GrpcWebClientChannel.xhr`); everywhere else (tests, a possible desktop
/// build) it is native gRPC over HTTP/2.
library;

export 'channel_factory_io.dart' if (dart.library.js_interop) 'channel_factory_web.dart';
