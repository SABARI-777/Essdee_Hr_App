import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:essdee_hr/services/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Streams [size] bytes in 1 MB chunks and records how many it sent before being cancelled.
class _BigFile implements HttpClientAdapter {
  final int size;
  final bool sendLength;
  int sent = 0;
  RequestOptions? lastRequest;

  _BigFile(this.size, {this.sendLength = true});

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body, Future<void>? cancel) async {
    lastRequest = options;
    var cancelled = false;
    unawaited(cancel?.then((_) => cancelled = true));
    Stream<Uint8List> chunks() async* {
      const chunk = 1024 * 1024;
      while (sent < size && !cancelled) {
        sent += chunk;
        yield Uint8List(chunk);
        await Future<void>.delayed(Duration.zero);
      }
    }

    return ResponseBody(chunks(), 200, headers: {
      if (sendLength) Headers.contentLengthHeader: ['$size'],
    });
  }

  @override
  void close({bool force = false}) {}
}

ApiClient _client(HttpClientAdapter adapter) =>
    ApiClient(Dio(BaseOptions(baseUrl: 'http://server'))..httpClientAdapter = adapter)..retryDelays = const [];

void main() {
  test('a small file downloads whole', () async {
    final bytes = await _client(_BigFile(3 * 1024 * 1024)).download('/files/a.pdf');
    expect(bytes.length, 3 * 1024 * 1024);
  });

  test('a file over 25 MB is refused from its size header', () async {
    final server = _BigFile(200 * 1024 * 1024);
    await expectLater(
      _client(server).download('/files/huge.mp4'),
      throwsA(isA<ApiException>().having((e) => e.message, 'message', contains('25 MB'))),
    );
    expect(server.sent, lessThan(5 * 1024 * 1024));
  });

  test('without a size header the download stops once it passes 25 MB', () async {
    final server = _BigFile(200 * 1024 * 1024, sendLength: false);
    await expectLater(_client(server).download('/files/huge.mp4'), throwsA(isA<ApiException>()));
    expect(server.sent, lessThan(30 * 1024 * 1024));
  });

  test('uploads have a send timeout', () async {
    final server = _BigFile(0);
    await _client(server)
        .uploadFile(doctype: 'Leave Application', docname: 'L1', file: MultipartFile.fromBytes([1], filename: 'a.txt'))
        .catchError((_) => '');
    expect(server.lastRequest!.sendTimeout, ApiClient.uploadTimeout);
  });
}
