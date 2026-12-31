"""The gRPC-Web gateway against a real gRPC server, spoken to the way a browser does."""
import base64
import http.client
import socket
import time
from concurrent import futures

import grpc
import pytest
from brickpi_nav_api import nav_pb2 as pb
from brickpi_nav_api import nav_pb2_grpc

from brickpi_navigation2 import grpcweb

PREFIX = '/brickpi.nav.v1.RobotService/'


class Fake(nav_pb2_grpc.RobotServiceServicer):
    def GetStatus(self, request, context):
        return pb.SystemStatus(mode=pb.MODE_IDLE, active_map='リビング')

    endless_open = 0

    def Subscribe(self, request, context):
        if request.scan_rate == 98:
            context.abort(grpc.StatusCode.RESOURCE_EXHAUSTED, '同時に開ける画面の数を超えました。')
        if request.scan_rate == 99:         # a stream that never ends by itself, like the real one
            Fake.endless_open += 1
            try:
                while context.is_active():
                    yield pb.Event(notice=pb.Notice(text='tick'))
                    time.sleep(0.02)
            finally:
                Fake.endless_open -= 1
            return
        for i in range(3):
            yield pb.Event(notice=pb.Notice(text=f'n{i}'))

    def Drive(self, request, context):
        return pb.DriveReply(accepted=True, linear=request.linear * 2)

    def GetMap(self, request, context):
        context.abort(grpc.StatusCode.NOT_FOUND, '地図「x」が見つかりません。')


@pytest.fixture
def gateway(tmp_path):
    server = grpc.server(futures.ThreadPoolExecutor(max_workers=4))
    nav_pb2_grpc.add_RobotServiceServicer_to_server(Fake(), server)
    port = server.add_insecure_port('127.0.0.1:0')
    server.start()
    (tmp_path / 'index.html').write_text('<html>app</html>')
    (tmp_path / 'main.dart.js').write_text('js')
    (tmp_path / 'canvaskit').mkdir()
    (tmp_path / 'canvaskit' / 'canvaskit.wasm').write_bytes(b'\0asm')
    (tmp_path.parent / 'secret.txt').write_text('secret')
    gw = grpcweb.Gateway(f'127.0.0.1:{port}', str(tmp_path), [PREFIX + 'Subscribe'], 0, '127.0.0.1')
    gw.start()
    yield gw
    gw.stop()
    server.stop(0)


def post(gw, method, message, content_type='application/grpc-web+proto'):
    body = grpcweb.frame(message.SerializeToString())
    if 'text' in content_type:
        body = base64.b64encode(body)
    conn = http.client.HTTPConnection('127.0.0.1', gw.port, timeout=5)
    conn.request('POST', PREFIX + method, body, {'Content-Type': content_type, 'X-Grpc-Web': '1'})
    response = conn.getresponse()
    data = response.read()
    conn.close()
    return response, data


def split(data):
    frames = grpcweb.parse_frames(data)
    messages = [p for flags, p in frames if not flags & 0x80]
    trailers = [p.decode() for flags, p in frames if flags & 0x80]
    assert len(trailers) == 1 and frames[-1][0] & 0x80, 'exactly one trailer frame, last'
    return messages, trailers[0]


def test_frame_round_trip_and_truncation():
    data = grpcweb.frame(b'abc') + grpcweb.frame(b'', 0x80)
    assert grpcweb.parse_frames(data) == [(0, b'abc'), (0x80, b'')]
    with pytest.raises(ValueError):
        grpcweb.parse_frames(data[:6])
    with pytest.raises(ValueError):
        grpcweb.parse_frames(b'\0\0')


def test_trailer_encodes_non_ascii_message():
    flags, payload = grpcweb.parse_frames(grpcweb.trailer_frame(5, '地図 x%'))[0]
    assert flags == 0x80
    assert payload == b'grpc-status: 5\r\ngrpc-message: %E5%9C%B0%E5%9B%B3 x%25\r\n'


def test_unary_call_binary(gateway):
    response, data = post(gateway, 'GetStatus', pb.Empty())
    assert response.status == 200
    assert response.getheader('Content-Type') == 'application/grpc-web+proto'
    assert response.getheader('Access-Control-Allow-Origin') == '*'
    messages, trailer = split(data)
    assert pb.SystemStatus.FromString(messages[0]).active_map == 'リビング'
    assert 'grpc-status: 0' in trailer


def test_unary_call_carries_the_request(gateway):
    _, data = post(gateway, 'Drive', pb.DriveCommand(linear=0.25))
    assert pb.DriveReply.FromString(split(data)[0][0]).linear == 0.5


def test_unary_call_text_mode(gateway):
    response, data = post(gateway, 'GetStatus', pb.Empty(), 'application/grpc-web-text')
    assert response.getheader('Content-Type') == 'application/grpc-web-text+proto'
    # each frame is base64 on its own, so padding can appear in the middle: decode piece by piece
    raw, rest = b'', data
    while rest:
        header = base64.b64decode(rest[:8])[:5]
        size = 5 + int.from_bytes(header[1:5], 'big')
        n = 4 * ((size + 2) // 3)
        raw += base64.b64decode(rest[:n])
        rest = rest[n:]
    messages, trailer = split(raw)
    assert pb.SystemStatus.FromString(messages[0]).mode == pb.MODE_IDLE and 'grpc-status: 0' in trailer


def test_server_stream(gateway):
    _, data = post(gateway, 'Subscribe', pb.SubscribeRequest())
    messages, trailer = split(data)
    assert [pb.Event.FromString(m).notice.text for m in messages] == ['n0', 'n1', 'n2']
    assert 'grpc-status: 0' in trailer


def test_grpc_error_becomes_trailer(gateway):
    response, data = post(gateway, 'GetMap', pb.MapRequest(map_name='x'))
    assert response.status == 200
    messages, trailer = split(data)
    assert messages == [] and 'grpc-status: 5' in trailer and 'grpc-message: %E5%9C%B0' in trailer


def test_unknown_method_is_unimplemented(gateway):
    _, data = post(gateway, 'NoSuchMethod', pb.Empty())
    assert 'grpc-status: 12' in split(data)[1]


def test_bad_requests(gateway):
    conn = http.client.HTTPConnection('127.0.0.1', gateway.port, timeout=5)
    conn.request('POST', PREFIX + 'GetStatus', b'{}', {'Content-Type': 'application/json'})
    assert conn.getresponse().status == 415
    conn.close()
    conn = http.client.HTTPConnection('127.0.0.1', gateway.port, timeout=5)
    conn.request('POST', PREFIX + 'GetStatus', b'\0\0\0', {'Content-Type': 'application/grpc-web+proto'})
    assert conn.getresponse().status == 400
    conn.close()


def test_cors_preflight(gateway):
    conn = http.client.HTTPConnection('127.0.0.1', gateway.port, timeout=5)
    conn.request('OPTIONS', PREFIX + 'GetStatus', headers={
        'Origin': 'http://other:1234', 'Access-Control-Request-Method': 'POST',
        'Access-Control-Request-Headers': 'content-type,x-grpc-web,x-user-agent'})
    response = conn.getresponse()
    response.read()
    assert response.status == 204
    allowed = response.getheader('Access-Control-Allow-Headers')
    assert all(h in allowed for h in ('content-type', 'x-grpc-web', 'x-user-agent'))
    conn.close()


def get(gw, path):
    conn = http.client.HTTPConnection('127.0.0.1', gw.port, timeout=5)
    conn.request('GET', path)
    response = conn.getresponse()
    data = response.read()
    conn.close()
    return response, data


def test_static_files(gateway):
    response, data = get(gateway, '/')
    assert response.status == 200 and data == b'<html>app</html>'
    assert response.getheader('Content-Type').startswith('text/html')
    assert get(gateway, '/index.html?v=3')[1] == b'<html>app</html>'
    assert get(gateway, '/main.dart.js')[0].getheader('Content-Type').startswith('text/javascript')
    assert get(gateway, '/canvaskit/canvaskit.wasm')[0].getheader('Content-Type') == 'application/wasm'
    assert get(gateway, '/missing.js')[0].status == 404


def test_static_files_are_not_sent_again_while_unchanged(gateway, tmp_path):
    def fetch(tag=None):
        conn = http.client.HTTPConnection('127.0.0.1', gateway.port, timeout=5)
        conn.request('GET', '/main.dart.js', headers={'If-None-Match': tag} if tag else {})
        response = conn.getresponse()
        data = response.read()
        conn.close()
        return response, data
    first, data = fetch()
    tag = first.getheader('ETag')
    assert first.status == 200 and data and tag and first.getheader('Cache-Control') == 'no-cache'
    again, nothing = fetch(tag)
    assert again.status == 304 and nothing == b'' and again.getheader('ETag') == tag
    assert fetch('"other", W/' + tag)[0].status == 304           # a list, and the weak form
    assert fetch('"something-else"')[0].status == 200
    (tmp_path / 'main.dart.js').write_text('console.log("a new build")')
    changed, data = fetch(tag)
    assert changed.status == 200 and data == b'console.log("a new build")' and changed.getheader('ETag') != tag


@pytest.mark.parametrize('path', ['/../secret.txt', '/%2e%2e/secret.txt', '/canvaskit/../../secret.txt',
                                  '/..%2fsecret.txt'])
def test_static_files_cannot_leave_the_web_directory(gateway, path):
    response, data = get(gateway, path)
    assert response.status == 404 and b'secret' not in data


def test_several_keep_alive_requests_on_one_connection(gateway):
    conn = http.client.HTTPConnection('127.0.0.1', gateway.port, timeout=5)
    for _ in range(3):
        conn.request('POST', PREFIX + 'GetStatus', grpcweb.frame(b''), {'Content-Type': 'application/grpc-web+proto'})
        response = conn.getresponse()
        assert 'grpc-status: 0' in split(response.read())[1]
    conn.close()


def test_stream_ends_when_the_browser_closes_only_its_sending_side(gateway):
    """A port relay passes on the browser's close as a half-close and goes on accepting data."""
    body = grpcweb.frame(pb.SubscribeRequest(scan_rate=99).SerializeToString())
    sock = socket.create_connection(('127.0.0.1', gateway.port))
    try:
        sock.sendall((f'POST {PREFIX}Subscribe HTTP/1.1\r\nHost: x\r\nContent-Type: application/grpc-web+proto\r\n'
                      f'Content-Length: {len(body)}\r\n\r\n').encode() + body)
        assert sock.recv(4096).startswith(b'HTTP/1.1 200')
        deadline = time.monotonic() + 3
        while not Fake.endless_open and time.monotonic() < deadline:
            time.sleep(0.01)
        assert Fake.endless_open == 1
        sock.shutdown(socket.SHUT_WR)       # still reading: writes to us keep succeeding
        deadline = time.monotonic() + 3
        while Fake.endless_open and time.monotonic() < deadline:
            sock.recv(65536)
        assert Fake.endless_open == 0
    finally:
        sock.close()


def poll(gw, key, message):
    body = grpcweb.frame(message.SerializeToString())
    conn = http.client.HTTPConnection('127.0.0.1', gw.port, timeout=5)
    conn.request('POST', PREFIX + 'Subscribe', body,
                 {'Content-Type': 'application/grpc-web+proto', 'X-Grpc-Web': '1', 'X-Stream-Poll': key})
    began = time.monotonic()
    data = conn.getresponse().read()
    conn.close()
    messages, trailer = split(data)
    return [pb.Event.FromString(m).notice.text for m in messages], trailer, time.monotonic() - began


def test_polled_stream_comes_in_short_complete_answers(gateway, monkeypatch):
    monkeypatch.setattr(grpcweb, 'POLL_IDLE', 0.4)
    endless = pb.SubscribeRequest(scan_rate=99)
    total = 0
    for _ in range(5):
        texts, trailer, took = poll(gateway, 'screen-1', endless)
        assert 'grpc-status: 0' in trailer and took < 0.5
        assert set(texts) <= {'tick'}
        total += len(texts)
    assert total >= 5
    assert Fake.endless_open == 1 and gateway.polled_count() == 1     # one stream behind all the answers
    deadline = time.monotonic() + 4                                   # the screen stops asking
    while (Fake.endless_open or gateway.polled_count()) and time.monotonic() < deadline:
        time.sleep(0.05)
    assert Fake.endless_open == 0 and gateway.polled_count() == 0


def test_polled_stream_reports_its_end_and_starts_anew(gateway):
    texts, trailer, _ = poll(gateway, 'screen-2', pb.SubscribeRequest())      # three events, then over
    while 'grpc-status: 0' in trailer:
        more, trailer, _ = poll(gateway, 'screen-2', pb.SubscribeRequest())
        texts += more
    assert texts == ['n0', 'n1', 'n2'] and 'grpc-status: 14' in trailer
    assert gateway.polled_count() == 0
    texts, _, _ = poll(gateway, 'screen-2', pb.SubscribeRequest())
    assert texts[:1] == ['n0']                                               # a fresh stream


def test_polled_stream_passes_on_a_refusal(gateway):
    texts, trailer, _ = poll(gateway, 'screen-3', pb.SubscribeRequest(scan_rate=98))
    assert texts == [] and 'grpc-status: 8' in trailer and gateway.polled_count() == 0
