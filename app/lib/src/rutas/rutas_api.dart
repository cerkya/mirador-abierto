import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../hoy/hoy_http.dart';
import 'rutas_models.dart';

sealed class RutasException implements Exception {
  const RutasException();
}

/// The phone could not reach the server, or it took too long.
class RutasOffline extends RutasException {
  const RutasOffline();
}

/// The server does not know one of the two stops (404).
class RutasParaderoNoEncontrado extends RutasException {
  const RutasParaderoNoEncontrado();
}

/// Any other error answer, or a body that is not a routes answer.
class RutasFallo extends RutasException {
  const RutasFallo();
}

/// The trip planner on the server. It sends only the two stop ids.
abstract interface class RutasApi {
  /// The scheduled options from stop [desde] to stop [hasta].
  Future<RutasRespuesta> plan(String desde, String hasta);
}

class HttpRutasApi implements RutasApi {
  HttpRutasApi({
    http.Client? client,
    this.baseUrl = miradorApiBase,
    this.timeout = const Duration(seconds: 12),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<RutasRespuesta> plan(String desde, String hasta) async {
    final uri = Uri.parse(
      '$baseUrl/v1/rutas',
    ).replace(queryParameters: {'desde': desde, 'hasta': hasta});
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const RutasOffline();
    } on TimeoutException {
      throw const RutasOffline();
    } on http.ClientException {
      throw const RutasOffline();
    }
    final body = utf8.decode(response.bodyBytes, allowMalformed: true);
    if (response.statusCode == 404 &&
        _error(body) == 'paradero_no_encontrado') {
      throw const RutasParaderoNoEncontrado();
    }
    if (response.statusCode != 200) throw const RutasFallo();
    try {
      return parseRutas(body);
    } on FormatException {
      throw const RutasFallo();
    }
  }

  String? _error(String body) {
    try {
      final json = jsonDecode(body);
      final error = json is Map ? json['error'] : null;
      return error is String ? error : null;
    } on FormatException {
      return null;
    }
  }
}
