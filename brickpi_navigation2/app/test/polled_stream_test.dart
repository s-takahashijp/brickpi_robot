import 'dart:async';

import 'package:brickpi_nav_app/src/api/polled_stream.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('short answers with the same id appear as one stream', () async {
    final ids = <String>[];
    var call = 0;
    final stream = polledStream<int>(
      open: (id) {
        ids.add(id);
        final n = call++;
        return Stream.fromIterable([n * 10, n * 10 + 1]);
      },
    );
    expect(await stream.take(6).toList(), [0, 1, 10, 11, 20, 21]);
    expect(ids.toSet().length, 1);
  });

  test('an error ends the stream', () async {
    var call = 0;
    final stream = polledStream<int>(open: (id) => call++ == 0 ? Stream.value(1) : Stream.error(StateError('refused')));
    final seen = <int>[];
    Object? error;
    var done = false;
    final finished = Completer<void>();
    stream.listen(
      seen.add,
      onError: (Object e) => error = e,
      onDone: () {
        done = true;
        finished.complete();
      },
    );
    await finished.future;
    expect(seen, [1]);
    expect(error, isA<StateError>());
    expect(done, isTrue);
  });

  test('answers without events that come at once do not spin', () async {
    var calls = 0;
    final sub = polledStream<int>(
      open: (id) {
        calls++;
        return const Stream<int>.empty();
      },
      pauseAfterEmpty: const Duration(milliseconds: 100),
    ).listen((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 350));
    await sub.cancel();
    expect(calls, inInclusiveRange(2, 5));
  });

  test('cancelling stops asking', () async {
    var calls = 0;
    final sub = polledStream<int>(
      open: (id) {
        calls++;
        return Stream<int>.periodic(const Duration(milliseconds: 20), (i) => i).take(2);
      },
    ).listen((_) {});
    await Future<void>.delayed(const Duration(milliseconds: 150));
    await sub.cancel();
    final then = calls;
    await Future<void>.delayed(const Duration(milliseconds: 150));
    expect(calls, then);
    expect(newStreamId(), isNot(newStreamId()));
  });
}
