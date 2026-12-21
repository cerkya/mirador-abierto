import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/paraderos/paraderos_api.dart';

import 'fakes.dart';

void main() {
  late List<http.BaseRequest> requests;

  HttpParaderosApi apiWith(
    Future<http.Response> Function(http.Request request) handler,
  ) {
    requests = [];
    return HttpParaderosApi(
      client: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
      baseUrl: 'https://api.test',
    );
  }

  test(
    'asks only GET /v1/paraderos, with no query, body or location',
    () async {
      final api = apiWith((_) async => http.Response.bytes(stopsBody(), 200));
      await api.fetch();
      final request = requests.single;
      expect(request.method, 'GET');
      expect(request.url.toString(), 'https://api.test/v1/paraderos');
      expect(request.url.query, isEmpty);
      expect(request.contentLength, anyOf(isNull, 0));
      expect(
        request.headers.keys.map((k) => k.toLowerCase()),
        isNot(contains('if-none-match')),
      );
    },
  );

  test('sends the saved ETag as If-None-Match', () async {
    final api = apiWith((_) async => http.Response('', 304));
    await api.fetch(etag: 'W/"abc"');
    expect(requests.single.headers['If-None-Match'], 'W/"abc"');
  });

  test('a 200 gives the bytes and the ETag', () async {
    final api = apiWith(
      (_) async =>
          http.Response.bytes(stopsBody(), 200, headers: {'etag': 'W/"abc"'}),
    );
    final response = await api.fetch();
    expect(response, isA<ParaderosDownloaded>());
    final downloaded = response as ParaderosDownloaded;
    expect(downloaded.bytes, stopsBody());
    expect(downloaded.etag, 'W/"abc"');
  });

  test('a 200 without an ETag is still a download', () async {
    final api = apiWith((_) async => http.Response.bytes(stopsBody(), 200));
    expect((await api.fetch() as ParaderosDownloaded).etag, isNull);
  });

  test('a 304 says the saved copy is current', () async {
    final api = apiWith((_) async => http.Response('', 304));
    expect(await api.fetch(etag: 'x'), isA<ParaderosNotModified>());
  });

  test('a server error is a ParaderosServerError', () async {
    for (final status in [500, 503, 404]) {
      final api = apiWith((_) async => http.Response('{}', status));
      expect(api.fetch, throwsA(isA<ParaderosServerError>()));
    }
  });

  test(
    'no connection, a timeout or a client failure is ParaderosOffline',
    () async {
      final failures = <Object>[
        const SocketException('no route'),
        http.ClientException('reset'),
      ];
      for (final failure in failures) {
        final api = apiWith((_) async => throw failure);
        expect(api.fetch, throwsA(isA<ParaderosOffline>()));
      }
      final slow = HttpParaderosApi(
        client: MockClient(
          (_) => Future.delayed(
            const Duration(milliseconds: 200),
            () => http.Response('', 200),
          ),
        ),
        timeout: const Duration(milliseconds: 20),
      );
      expect(slow.fetch, throwsA(isA<ParaderosOffline>()));
    },
  );
}
