import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'empresa_models.dart';

/// The company registry check, as the app needs it.
abstract interface class EmpresasApi {
  /// Companies whose name starts with, or whose NIT is, [q].
  Future<List<Empresa>> buscar(String q);

  /// The verdict and the six sources for one company.
  Future<Verificacion> verificar(String nit);
}

sealed class EmpresasException implements Exception {
  const EmpresasException();
}

/// The phone could not reach the server.
class EmpresasOffline extends EmpresasException {
  const EmpresasOffline();
}

/// The server answered with an error or something unreadable.
class EmpresasServerError extends EmpresasException {
  const EmpresasServerError();
}

class HttpEmpresasApi implements EmpresasApi {
  HttpEmpresasApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<List<Empresa>> buscar(String q) async {
    final uri = Uri.parse(
      '$baseUrl/v1/empresas',
    ).replace(queryParameters: {'q': q});
    final response = await _get(uri);
    if (response.statusCode == 400) return const [];
    return empresasFromSearch(_json(response));
  }

  @override
  Future<Verificacion> verificar(String nit) async {
    final uri = Uri.parse('$baseUrl/v1/empresas/${Uri.encodeComponent(nit)}');
    return Verificacion.fromJson(_json(await _get(uri)));
  }

  Future<http.Response> _get(Uri uri) async {
    try {
      return await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const EmpresasOffline();
    } on TimeoutException {
      throw const EmpresasOffline();
    } on http.ClientException {
      throw const EmpresasOffline();
    }
  }

  Map<String, Object?> _json(http.Response response) {
    if (response.statusCode != 200) throw const EmpresasServerError();
    try {
      final body = jsonDecode(utf8.decode(response.bodyBytes));
      if (body is Map) return body.cast<String, Object?>();
    } on FormatException {
      throw const EmpresasServerError();
    }
    throw const EmpresasServerError();
  }
}
