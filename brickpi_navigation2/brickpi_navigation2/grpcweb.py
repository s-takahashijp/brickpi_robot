"""HTTP front door for browsers: the web app's files and gRPC-Web on one port.

Browsers cannot speak gRPC itself (HTTP/2 trailers), so the web app uses gRPC-Web: an HTTP/1.1 POST to
/<package>.<Service>/<Method> whose body is one length-prefixed message; the answer is a stream of
length-prefixed messages followed by one "trailer" frame carrying grpc-status. This gateway passes the
raw message bytes on to the real gRPC server (no knowledge of the message types needed).

Frame: 1 byte flags (0 = message, 0x80 = trailers) + 4 bytes big-endian length + payload.
Both encodings are accepted: application/grpc-web(+proto) is binary, application/grpc-web-text is base64.
"""
import base64
import mimetypes
import os
import posixpath
import struct
import select
import socket
import collections
import threading
import time
import urllib.parse
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import grpc

TRAILER_FLAG = 0x80
MAX_REQUEST = 4 * 1024 * 1024
CORS = {
    'Access-Control-Allow-Origin': '*',
    'Access-Control-Allow-Methods': 'POST, OPTIONS',
    'Access-Control-Allow-Headers': 'content-type, x-grpc-web, x-user-agent, grpc-timeout, x-stream-poll',
    'Access-Control-Expose-Headers': 'grpc-status, grpc-message',
    'Access-Control-Max-Age': '86400',
}
mimetypes.add_type('application/wasm', '.wasm')
mimetypes.add_type('text/javascript', '.js')
mimetypes.add_type('text/javascript', '.mjs')


def frame(payload, flags=0):
    return struct.pack('>BI', flags, len(payload)) + payload


def trailer_frame(code, message=''):
    """The closing frame: grpc-status and, when given, the percent-encoded grpc-message."""
    text = f'grpc-status: {code}\r\n'
    if message:
        text += 'grpc-message: ' + urllib.parse.quote(message, safe=" !#$&'()*+,-./:;=?@[]^_`{|}~") + '\r\n'
    return frame(text.encode('ascii'), TRAILER_FLAG)


def parse_frames(body):
    """[(flags, payload), ...]; raises ValueError when the body is not whole frames."""
    frames, pos = [], 0
    while pos < len(body):
        if len(body) - pos < 5:
            raise ValueError('truncated frame header')
        flags, length = struct.unpack_from('>BI', body, pos)
        pos += 5
        if len(body) - pos < length:
            raise ValueError('truncated frame')
        frames.append((flags, body[pos:pos + length]))
        pos += length
    return frames


def safe_path(root, url_path):
    """File below `root` for a URL path, or None when the path tries to leave it."""
    path = posixpath.normpath(urllib.parse.unquote(url_path.split('?', 1)[0].split('#', 1)[0]))
    parts = [p for p in path.split('/') if p not in ('', '.')]
    if '..' in parts:
        return None
    full = os.path.join(root, *parts)
    if os.path.isdir(full):
        full = os.path.join(full, 'index.html')
    return full


def peer_closed(sock):
    """True once the other side has closed its sending side and nothing is left to read."""
    try:
        if not select.select([sock], [], [], 0)[0]:
            return False
        return sock.recv(1, socket.MSG_PEEK) == b''
    except (OSError, ValueError):
        return True


POLL_WAIT = 1.0        # s a poll waits for the first event before it answers with nothing
POLL_GATHER = 0.04     # s more, so that events arriving together go out in one answer
POLL_IDLE = 5.0        # s without a poll: the screen is gone, its stream is ended
POLL_BACKLOG = 4000    # events waiting for a poll before the stream is given up


class PolledStream:
    """One server stream that a screen fetches in short answers (header x-stream-poll).

    Some port relays between a browser and this PC hand an answer on only once it is complete, so an
    endless answer never arrives. A screen can ask for the same stream piece by piece instead: every
    request with the same id gets the events that have come since the last one, and ends at once.
    """

    def __init__(self, call):
        self.call = call
        self.events = collections.deque()
        self.changed = threading.Condition()
        self.error = None           # (status, message) once the stream is over
        self.polled = time.monotonic()
        self.busy = False           # one poll at a time
        threading.Thread(target=self._read, name='polled-stream', daemon=True).start()

    def _read(self):
        try:
            for message in self.call:
                with self.changed:
                    self.events.append(message)
                    if len(self.events) > POLL_BACKLOG:
                        self.error = (grpc.StatusCode.RESOURCE_EXHAUSTED.value[0], 'events were not fetched')
                    self.changed.notify_all()
                if self.error:
                    self.call.cancel()
                    return
            error = (grpc.StatusCode.UNAVAILABLE.value[0], 'the stream has ended')
        except grpc.RpcError as e:
            error = (e.code().value[0], e.details() or '')
        with self.changed:
            self.error = self.error or error
            self.changed.notify_all()

    def take(self):
        """Events since the last poll (waits a little for the first), and the stream's end if reached."""
        with self.changed:
            self.polled = time.monotonic()
            self.changed.wait_for(lambda: self.events or self.error, POLL_WAIT)
            if self.events and not self.error:
                self.changed.wait_for(lambda: self.error, POLL_GATHER)
            events = list(self.events)
            self.events.clear()
            self.polled = time.monotonic()
            return events, self.error


class Gateway:
    """Serve `web_dir` and forward gRPC-Web calls to the gRPC server at `target`."""

    def __init__(self, target, web_dir, streaming_methods, port, host='0.0.0.0', unary_timeout=120.0):
        self.web_dir = web_dir
        self.streaming_methods = set(streaming_methods)    # full paths: /pkg.Service/Method
        self.unary_timeout = unary_timeout
        self.channel = grpc.insecure_channel(target, options=[
            ('grpc.max_receive_message_length', 64 * 1024 * 1024)])
        self._polled = {}           # id from the screen -> PolledStream
        self._polled_lock = threading.Lock()
        self._stopped = threading.Event()
        gateway = self

        class Handler(BaseHTTPRequestHandler):
            protocol_version = 'HTTP/1.1'

            def log_message(self, *args):   # quiet: one line per request would flood the log
                pass

            def do_OPTIONS(self):
                self.send_response(204)
                for k, v in CORS.items():
                    self.send_header(k, v)
                self.send_header('Content-Length', '0')
                self.end_headers()

            def do_GET(self):
                gateway.serve_file(self, head=False)

            def do_HEAD(self):
                gateway.serve_file(self, head=True)

            def do_POST(self):
                gateway.call(self)

        self.httpd = ThreadingHTTPServer((host, port), Handler)
        self.httpd.daemon_threads = True
        self.port = self.httpd.server_address[1]
        self._thread = threading.Thread(target=self.httpd.serve_forever, name='http', daemon=True)

    def start(self):
        self._thread.start()
        threading.Thread(target=self._reap, name='polled-reaper', daemon=True).start()

    def _reap(self):
        """End the streams whose screen has stopped asking (closed, reloaded, out of reach)."""
        while not self._stopped.wait(1.0):
            now = time.monotonic()
            with self._polled_lock:
                gone = [k for k, st in self._polled.items()
                        if not st.busy and (st.error or now - st.polled > POLL_IDLE)]
                streams = [self._polled.pop(k) for k in gone]
            for st in streams:
                st.call.cancel()

    def polled_count(self):
        with self._polled_lock:
            return len(self._polled)

    def _poll(self, method, request, key, send):
        """One short answer of a polled stream; raises nothing, reports the end as a trailer."""
        with self._polled_lock:
            st = self._polled.get(key)
            if st is None:
                st = self._polled[key] = PolledStream(self.channel.unary_stream(method)(request))
            elif st.busy:
                st = None
            if st is not None:
                st.busy = True
        if st is None:
            send(trailer_frame(grpc.StatusCode.ABORTED.value[0], 'this stream is being fetched already'))
            return
        try:
            events, error = st.take()
        finally:
            st.busy = False
        for message in events:
            send(frame(message))
        if error:
            with self._polled_lock:
                if self._polled.get(key) is st:
                    del self._polled[key]
            st.call.cancel()
            send(trailer_frame(*error))
        else:
            send(trailer_frame(0))

    def stop(self):
        self._stopped.set()
        with self._polled_lock:
            streams, self._polled = list(self._polled.values()), {}
        for st in streams:
            st.call.cancel()
        self.httpd.shutdown()
        self.httpd.server_close()
        self.channel.close()

    # ---------------------------------------------------------------- static files
    def serve_file(self, handler, head):
        path = safe_path(self.web_dir, handler.path) if self.web_dir else None
        if path is None or not os.path.isfile(path):
            body = 'Not found'.encode()
            if self.web_dir and not os.path.isfile(os.path.join(self.web_dir, 'index.html')):
                body = ('The web app has not been built yet (app/tool/build_web.sh, then colcon build).'
                        ).encode()
            handler.send_response(404)
            handler.send_header('Content-Type', 'text/plain; charset=utf-8')
            handler.send_header('Content-Length', str(len(body)))
            handler.end_headers()
            if not head:
                handler.wfile.write(body)
            return
        # A new build must show up on reload, so the browser asks every time ("no-cache"); the tag
        # lets it keep what has not changed (the app is about 18 MB to download otherwise).
        stat = os.stat(path)
        etag = f'"{stat.st_mtime_ns:x}-{stat.st_size:x}"'
        known = [tag.strip().removeprefix('W/') for tag in handler.headers.get('If-None-Match', '').split(',')]
        if etag in known:
            handler.send_response(304)
            handler.send_header('ETag', etag)
            handler.send_header('Cache-Control', 'no-cache')
            handler.end_headers()
            return
        with open(path, 'rb') as f:
            body = f.read()
        kind = mimetypes.guess_type(path)[0] or 'application/octet-stream'
        if kind.startswith('text/') or kind == 'application/json':
            kind += '; charset=utf-8'
        handler.send_response(200)
        handler.send_header('Content-Type', kind)
        handler.send_header('Content-Length', str(len(body)))
        handler.send_header('ETag', etag)
        handler.send_header('Cache-Control', 'no-cache')
        handler.end_headers()
        if not head:
            handler.wfile.write(body)

    # ---------------------------------------------------------------- gRPC-Web
    def call(self, handler):
        kind = handler.headers.get('Content-Type', '').split(';')[0].strip().lower()
        if not kind.startswith('application/grpc-web'):
            self._plain(handler, 415, 'expected application/grpc-web')
            return
        text = kind.startswith('application/grpc-web-text')
        length = int(handler.headers.get('Content-Length') or 0)
        if length > MAX_REQUEST:
            self._plain(handler, 413, 'request too large')
            return
        body = handler.rfile.read(length)
        try:
            if text:
                body = base64.b64decode(body)
            frames = [p for flags, p in parse_frames(body) if not flags & TRAILER_FLAG]
            if len(frames) != 1:
                raise ValueError('expected exactly one message')
        except ValueError as e:     # includes binascii.Error
            self._plain(handler, 400, f'bad gRPC-Web request: {e}')
            return

        encode = base64.b64encode if text else (lambda b: b)
        handler.send_response(200)
        for k, v in CORS.items():
            handler.send_header(k, v)
        handler.send_header('Content-Type', 'application/grpc-web-text+proto' if text
                            else 'application/grpc-web+proto')
        handler.send_header('Cache-Control', 'no-store')
        handler.send_header('X-Accel-Buffering', 'no')
        handler.send_header('Transfer-Encoding', 'chunked')
        handler.end_headers()

        def send(data):
            data = encode(data)
            handler.wfile.write(b'%x\r\n' % len(data) + data + b'\r\n')
            handler.wfile.flush()

        method = handler.path.split('?', 1)[0]
        call = None
        try:
            poll = handler.headers.get('X-Stream-Poll', '').strip()
            if method in self.streaming_methods and poll:
                self._poll(method, frames[0], poll[:64], send)
                handler.wfile.write(b'0\r\n\r\n')
                return
            if method in self.streaming_methods:
                call = self.channel.unary_stream(method)(frames[0])
                for message in call:
                    if peer_closed(handler.connection):
                        # The browser closed the page. Behind a port relay that shows only as the end
                        # of its sending side: writing goes on working for ever, so without this
                        # check the stream would stay open and use up one of the server's screens.
                        handler.close_connection = True
                        return
                    send(frame(message))
            else:
                send(frame(self.channel.unary_unary(method)(frames[0], timeout=self.unary_timeout)))
            send(trailer_frame(0))
            handler.wfile.write(b'0\r\n\r\n')
        except grpc.RpcError as e:
            try:
                send(trailer_frame(e.code().value[0], e.details() or ''))
                handler.wfile.write(b'0\r\n\r\n')
            except OSError:
                pass
        except OSError:
            pass                    # the browser went away
        finally:
            if call is not None:
                call.cancel()       # ends the server's stream when the browser closed the page

    @staticmethod
    def _plain(handler, status, text):
        body = text.encode()
        handler.send_response(status)
        for k, v in CORS.items():
            handler.send_header(k, v)
        handler.send_header('Content-Type', 'text/plain; charset=utf-8')
        handler.send_header('Content-Length', str(len(body)))
        handler.end_headers()
        handler.wfile.write(body)
