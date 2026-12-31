import 'package:brickpi_nav_app/src/api/grpc_robot_api.dart';
import 'package:brickpi_nav_app/src/api/robot_api.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:grpc/grpc_or_grpcweb.dart' show GrpcError;

/// How errors of the gRPC layer are turned into what the screens show.
void main() {
  test('a server that cannot be reached', () {
    final e = toApiException(const GrpcError.unavailable('connection refused'));
    expect(e.failure, ApiFailure.unreachable);
    expect(e.userMessage, 'サーバーに接続できません');
  });

  test('what a browser reports when the request never arrived', () {
    // XMLHttpRequest gives no reason when the connection is refused, the
    // network is down or the answer is blocked (CORS).
    final e = toApiException(const GrpcError.unknown('HTTP request completed without a status (potential CORS issue)'));
    expect(e.failure, ApiFailure.unreachable);
  });

  test('no answer in time', () {
    final e = toApiException(const GrpcError.deadlineExceeded('Deadline exceeded'));
    expect(e.failure, ApiFailure.timeout);
    expect(e.userMessage, contains('返事がありません'));
  });

  test('a "no" of the server that comes as an error is shown in its own words', () {
    final notFound = toApiException(const GrpcError.notFound('地図「2階」が見つかりません'));
    expect(notFound.failure, ApiFailure.refused);
    expect(notFound.userMessage, '地図「2階」が見つかりません');

    final tooMany = toApiException(const GrpcError.resourceExhausted(' 同時に開ける画面の数を超えました。 '));
    expect(tooMany.failure, ApiFailure.refused);
    expect(tooMany.userMessage, '同時に開ける画面の数を超えました。');

    expect(toApiException(const GrpcError.failedPrecondition('いまはできません')).failure, ApiFailure.refused);
    expect(toApiException(const GrpcError.invalidArgument('名前が長すぎます')).failure, ApiFailure.refused);
  });

  test('without a sentence, or for a fault of the programs, it is called an error', () {
    final bare = toApiException(const GrpcError.notFound());
    expect(bare.failure, ApiFailure.server);
    expect(bare.userMessage, 'サーバーでエラーが起きました(NOT_FOUND)');

    final crash = toApiException(const GrpcError.unknown('Exception calling application: boom'));
    expect(crash.failure, ApiFailure.server);
    expect(crash.userMessage, 'サーバーでエラーが起きました(UNKNOWN: Exception calling application: boom)');

    expect(toApiException(const GrpcError.unimplemented('Method not found!')).failure, ApiFailure.server);
    expect(toApiException(const GrpcError.internal('x')).failure, ApiFailure.server);
  });

  test('the sentences for the user', () {
    expect(const ApiException(ApiFailure.refused).userMessage, 'いまはできません');
    expect(const ApiException(ApiFailure.server).userMessage, 'サーバーでエラーが起きました');
    expect(const ApiException(ApiFailure.refused, '文').toString(), contains('refused'));
  });
}
