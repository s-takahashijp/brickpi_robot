import 'dart:async';
import 'dart:math';

/// Presents a server stream that is fetched in short answers as one endless
/// stream.
///
/// Why this exists: between the browser and the navigation server there can
/// be a port relay (Docker, WSL) that hands an answer on only once it is
/// complete. An endless answer then never arrives, and the screen stays
/// "disconnected" although everything else works. So the screen asks again
/// and again with the same [id] (sent as the header `x-stream-poll`); the
/// server keeps one stream per id and ends every answer at once with the
/// events that have come since the last one.
///
/// [open] starts one such call. A call that ends normally is followed by the
/// next one; an error ends the stream (the caller reconnects, with a new id).
/// Against a server that does not know the header the first call simply never
/// ends, which is the ordinary stream.
Stream<T> polledStream<T>({
  required Stream<T> Function(String id) open,
  Duration pauseAfterEmpty = const Duration(milliseconds: 200),
  Duration emptyIsQuick = const Duration(milliseconds: 50),
}) {
  final id = newStreamId();
  late final StreamController<T> out;
  StreamSubscription<T>? call;
  Timer? pause;
  var closed = false;

  void ask() {
    if (closed) return;
    final began = DateTime.now();
    var events = 0;
    try {
      call = open(id).listen(
        (event) {
          events++;
          if (!closed) out.add(event);
        },
        onError: (Object error, StackTrace stack) {
          if (closed) return;
          closed = true;
          out.addError(error, stack);
          unawaited(call?.cancel());
          unawaited(out.close());
        },
        onDone: () {
          if (closed) return;
          // Nothing, and at once: not a server that waits for events. Do not spin.
          if (events == 0 && DateTime.now().difference(began) < emptyIsQuick) {
            pause = Timer(pauseAfterEmpty, ask);
          } else {
            ask();
          }
        },
      );
    } catch (error, stack) {
      closed = true;
      out.addError(error, stack);
      unawaited(out.close());
    }
  }

  out = StreamController<T>(
    onListen: ask,
    onCancel: () async {
      closed = true;
      pause?.cancel();
      await call?.cancel();
    },
  );
  return out.stream;
}

final Random _random = Random();

/// An id that tells this screen's stream from every other one.
String newStreamId() {
  final time = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final salt = List.generate(3, (_) => _random.nextInt(1 << 30).toRadixString(36)).join();
  return '$time-$salt';
}
