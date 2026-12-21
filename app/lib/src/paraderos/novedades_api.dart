import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'novedades_models.dart';

/// A stop's service news. It sends only the stop's id.
abstract interface class NovedadesApi {
  /// The news in force at [paraderoId], newest first; empty when there is
  /// none or the server could not answer.
  Future<List<Novedad>> fetch(String paraderoId);
}

class HttpNovedadesApi implements NovedadesApi {
  HttpNovedadesApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<List<Novedad>> fetch(String paraderoId) async {
    final uri = Uri.parse(
      '$baseUrl/v1/paraderos/${Uri.encodeComponent(paraderoId)}/novedades',
    );
    try {
      final response = await _client.get(uri).timeout(timeout);
      if (response.statusCode != 200) return const [];
      return parseNovedades(utf8.decode(response.bodyBytes));
    } on Exception {
      return const [];
    }
  }
}
