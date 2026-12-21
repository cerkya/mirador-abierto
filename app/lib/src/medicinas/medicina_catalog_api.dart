import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// What the server answered about the catalog.
sealed class CatalogResponse {
  const CatalogResponse();
}

/// The stored copy is still current (HTTP 304).
class CatalogNotModified extends CatalogResponse {
  const CatalogNotModified();
}

/// A new catalog body and the ETag that names it.
class CatalogDownloaded extends CatalogResponse {
  const CatalogDownloaded(this.bytes, {this.etag});

  final Uint8List bytes;
  final String? etag;
}

sealed class CatalogException implements Exception {
  const CatalogException();
}

/// The phone could not reach the server.
class CatalogOffline extends CatalogException {
  const CatalogOffline();
}

/// The server answered with an error.
class CatalogServerError extends CatalogException {
  const CatalogServerError();
}

/// The medicine catalog download, as the app needs it.
abstract interface class MedicinaCatalogApi {
  /// Asks for the catalog, sending [etag] so an unchanged one is not sent again.
  Future<CatalogResponse> fetch({String? etag});
}

class HttpMedicinaCatalogApi implements MedicinaCatalogApi {
  HttpMedicinaCatalogApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<CatalogResponse> fetch({String? etag}) async {
    final uri = Uri.parse('$baseUrl/v1/medicamentos/catalogo');
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: {'If-None-Match': ?etag})
          .timeout(timeout);
    } on SocketException {
      throw const CatalogOffline();
    } on TimeoutException {
      throw const CatalogOffline();
    } on http.ClientException {
      throw const CatalogOffline();
    }
    if (response.statusCode == 304) return const CatalogNotModified();
    if (response.statusCode != 200) throw const CatalogServerError();
    return CatalogDownloaded(
      response.bodyBytes,
      etag: response.headers['etag'],
    );
  }
}
