import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// The address of the Mirador API.
const miradorApiBase = 'https://api-mirador.cerkya.com';

sealed class HoyException implements Exception {
  const HoyException();
}

/// The phone could not reach the server.
class HoyOffline extends HoyException {
  const HoyOffline();
}

/// The server answered with an error or something unreadable.
class HoyServerError extends HoyException {
  const HoyServerError();
}

/// What the server answered about a file kept on the phone.
sealed class HoyFileResponse {
  const HoyFileResponse();
}

/// The stored copy is still current (HTTP 304).
class HoyFileNotModified extends HoyFileResponse {
  const HoyFileNotModified();
}

/// A new file and the ETag that names it.
class HoyFileDownloaded extends HoyFileResponse {
  const HoyFileDownloaded(this.bytes, {this.etag});

  final Uint8List bytes;
  final String? etag;
}

/// One plain GET of a fixed path. It never carries anything about the person;
/// the only query any caller adds is the town chosen in Ajustes.
class HoyHttp {
  HoyHttp({
    http.Client? client,
    this.baseUrl = miradorApiBase,
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  /// Asks for [path], sending [etag] so an unchanged file is not sent again.
  Future<http.Response> get(String path, {String? etag}) async {
    try {
      return await _client
          .get(Uri.parse('$baseUrl$path'), headers: {'If-None-Match': ?etag})
          .timeout(timeout);
    } on SocketException {
      throw const HoyOffline();
    } on TimeoutException {
      throw const HoyOffline();
    } on http.ClientException {
      throw const HoyOffline();
    }
  }

  /// [get] as a file answer: 200 with bytes, 304, or an error.
  Future<HoyFileResponse> getFile(String path, {String? etag}) async {
    final response = await get(path, etag: etag);
    if (response.statusCode == 304) return const HoyFileNotModified();
    if (response.statusCode != 200) throw const HoyServerError();
    return HoyFileDownloaded(
      response.bodyBytes,
      etag: response.headers['etag'],
    );
  }
}
