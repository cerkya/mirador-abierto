import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/medicinas/medicina_catalog_api.dart';

void main() {
  late List<http.Request> requests;

  HttpMedicinaCatalogApi apiWith(
    Future<http.Response> Function(http.Request request) handler, {
    Duration timeout = const Duration(seconds: 5),
  }) {
    requests = [];
    return HttpMedicinaCatalogApi(
      client: MockClient((request) {
        requests.add(request);
        return handler(request);
      }),
      timeout: timeout,
    );
  }

  test('asks /v1/medicamentos/catalogo and reads the body and ETag', () async {
    final api = apiWith(
      (_) async => http.Response.bytes(
        utf8.encode('{"items":[]}'),
        200,
        headers: {'etag': '"abc"'},
      ),
    );
    final response = await api.fetch();
    expect(
      requests.single.url.toString(),
      'https://api-mirador.cerkya.com/v1/medicamentos/catalogo',
    );
    expect(requests.single.headers.containsKey('if-none-match'), isFalse);
    expect(response, isA<CatalogDownloaded>());
    final downloaded = response as CatalogDownloaded;
    expect(utf8.decode(downloaded.bytes), '{"items":[]}');
    expect(downloaded.etag, '"abc"');
  });

  test('sends the stored ETag in If-None-Match', () async {
    final api = apiWith((_) async => http.Response('', 304));
    await api.fetch(etag: '"abc"');
    expect(requests.single.headers['if-none-match'], '"abc"');
  });

  test('a 304 means the stored catalog is current', () async {
    final api = apiWith((_) async => http.Response('', 304));
    expect(await api.fetch(etag: '"abc"'), isA<CatalogNotModified>());
  });

  test('a server error is told apart from being offline', () async {
    final api = apiWith((_) async => http.Response('{}', 503));
    await expectLater(api.fetch(), throwsA(isA<CatalogServerError>()));
  });

  test('no connection and a timeout both read as offline', () async {
    final down = apiWith((_) async => throw const SocketException('down'));
    await expectLater(down.fetch(), throwsA(isA<CatalogOffline>()));
    final slow = apiWith(
      (_) => Completer<http.Response>().future,
      timeout: const Duration(milliseconds: 10),
    );
    await expectLater(slow.fetch(), throwsA(isA<CatalogOffline>()));
  });
}
