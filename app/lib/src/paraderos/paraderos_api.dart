import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// What the server answered about the stops file.
sealed class ParaderosResponse {
  const ParaderosResponse();
}

/// The stored copy is still current (HTTP 304).
class ParaderosNotModified extends ParaderosResponse {
  const ParaderosNotModified();
}

/// A new stops file and the ETag that names it.
class ParaderosDownloaded extends ParaderosResponse {
  const ParaderosDownloaded(this.bytes, {this.etag});

  final Uint8List bytes;
  final String? etag;
}

sealed class ParaderosException implements Exception {
  const ParaderosException();
}

/// The phone could not reach the server.
class ParaderosOffline extends ParaderosException {
  const ParaderosOffline();
}

/// The server answered with an error.
class ParaderosServerError extends ParaderosException {
  const ParaderosServerError();
}

/// The stops download, as the app needs it. It sends nothing about the person.
abstract interface class ParaderosApi {
  /// Asks for the file, sending [etag] so an unchanged one is not sent again.
  Future<ParaderosResponse> fetch({String? etag});
}

class HttpParaderosApi implements ParaderosApi {
  HttpParaderosApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 60),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<ParaderosResponse> fetch({String? etag}) async {
    final uri = Uri.parse('$baseUrl/v1/paraderos');
    final http.Response response;
    try {
      response = await _client
          .get(uri, headers: {'If-None-Match': ?etag})
          .timeout(timeout);
    } on SocketException {
      throw const ParaderosOffline();
    } on TimeoutException {
      throw const ParaderosOffline();
    } on http.ClientException {
      throw const ParaderosOffline();
    }
    if (response.statusCode == 304) return const ParaderosNotModified();
    if (response.statusCode != 200) throw const ParaderosServerError();
    return ParaderosDownloaded(
      response.bodyBytes,
      etag: response.headers['etag'],
    );
  }
}
