import 'package:grpc/grpc_web.dart' show GrpcWebClientChannel;
import 'package:grpc/service_api.dart' show ClientChannel;

/// gRPC-Web to [endpoint] (scheme, host and port of the HTTP server that also
/// serves this app). Every call is a POST to
/// `<endpoint>/brickpi.nav.v1.RobotService/<Method>`; a path in [endpoint] is
/// ignored by the client library.
ClientChannel openChannel(Uri endpoint) => GrpcWebClientChannel.xhr(endpoint);
