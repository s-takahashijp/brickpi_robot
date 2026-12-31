import 'package:grpc/grpc.dart' as grpc;
import 'package:grpc/service_api.dart' show ClientChannel;

/// Native gRPC (HTTP/2) to the host and port of [endpoint].
ClientChannel openChannel(Uri endpoint) => grpc.ClientChannel(
  endpoint.host,
  port: endpoint.hasPort ? endpoint.port : 5001,
  options: grpc.ChannelOptions(
    credentials: endpoint.isScheme('https')
        ? const grpc.ChannelCredentials.secure()
        : const grpc.ChannelCredentials.insecure(),
  ),
);
