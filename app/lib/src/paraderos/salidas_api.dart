import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'salidas_models.dart';

sealed class SalidasException implements Exception {
  const SalidasException();
}

/// The phone could not reach the server.
class SalidasOffline extends SalidasException {
  const SalidasOffline();
}

/// The server has no times for this stop now: 503, a bad answer or an unknown stop.
class SalidasUnavailable extends SalidasException {
  const SalidasUnavailable();
}

/// A stop's scheduled departures. It sends only the stop's id.
abstract interface class SalidasApi {
  /// The routes that leave [paraderoId] in the next hour and a half.
  Future<List<RutaSalidas>> fetch(String paraderoId);
}

class HttpSalidasApi implements SalidasApi {
  HttpSalidasApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<List<RutaSalidas>> fetch(String paraderoId) async {
    final uri = Uri.parse(
      '$baseUrl/v1/paraderos/${Uri.encodeComponent(paraderoId)}/salidas',
    );
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const SalidasOffline();
    } on TimeoutException {
      throw const SalidasOffline();
    } on http.ClientException {
      throw const SalidasOffline();
    }
    if (response.statusCode != 200) throw const SalidasUnavailable();
    try {
      return parseSalidas(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const SalidasUnavailable();
    }
  }
}
