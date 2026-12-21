import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'clinica.dart';

/// Health provider sites from the Mirador API.
abstract interface class ClinicasApi {
  /// The REPS sites whose name has the words of [q], or whose NIT or code
  /// is [q], optionally only in the towns starting with [municipio].
  Future<BusquedaClinicas> buscar(String q, {String? municipio});
}

sealed class ClinicasException implements Exception {
  const ClinicasException();
}

/// The phone could not reach the server.
class ClinicasOffline extends ClinicasException {
  const ClinicasOffline();
}

/// The server answered with an error or something unreadable.
class ClinicasServerError extends ClinicasException {
  const ClinicasServerError();
}

class HttpClinicasApi implements ClinicasApi {
  HttpClinicasApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<BusquedaClinicas> buscar(String q, {String? municipio}) async {
    final uri = Uri.parse(
      '$baseUrl/v1/clinicas',
    ).replace(queryParameters: {'q': q, 'municipio': ?municipio});
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const ClinicasOffline();
    } on TimeoutException {
      throw const ClinicasOffline();
    } on http.ClientException {
      throw const ClinicasOffline();
    }
    if (response.statusCode != 200) throw const ClinicasServerError();
    final Object? body;
    try {
      body = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ClinicasServerError();
    }
    final resultados = body is Map ? body['resultados'] : null;
    final url = body is Map ? body['urlReps'] : null;
    if (resultados is! List || url is! String) {
      throw const ClinicasServerError();
    }
    final corte = (body as Map)['fechaCorte'];
    return BusquedaClinicas(
      fechaCorte: corte is String ? corte : null,
      urlReps: url,
      resultados: [for (final raw in resultados) ?Clinica.tryFromJson(raw)],
    );
  }
}
