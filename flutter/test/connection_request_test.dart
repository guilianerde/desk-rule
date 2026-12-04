import 'package:flutter_hbb/common/connection_request.dart';
import 'package:flutter_test/flutter_test.dart';

bool request({
  String id = '192.168.1.10',
  bool file = false,
  bool camera = false,
  bool terminal = false,
  bool tunnel = false,
  bool rdp = false,
}) {
  return canRequestConnection(
    peerId: id,
    isFileTransfer: file,
    isViewCamera: camera,
    isTerminal: terminal,
    isTcpTunneling: tunnel,
    isRdp: rdp,
  );
}

void main() {
  test('allows normal and specialized connection requests', () {
    expect(request(), isTrue);
    expect(request(file: true), isTrue);
    expect(request(camera: true), isTrue);
    expect(request(terminal: true), isTrue);
    expect(request(tunnel: true), isTrue);
    expect(request(rdp: true), isTrue);
  });

  test('rejects empty destinations and ambiguous connection modes', () {
    expect(request(id: ''), isFalse);
    expect(request(id: '  '), isFalse);
    expect(request(file: true, terminal: true), isFalse);
    expect(request(camera: true, tunnel: true), isFalse);
  });
}
