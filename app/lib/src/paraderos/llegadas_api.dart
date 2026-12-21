import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'llegadas_models.dart';

sealed class LlegadasException implements Exception {
  const LlegadasException();
}

/// The phone could not reach the server.
class LlegadasOffline extends LlegadasException {
  const LlegadasOffline();
}

/// The server has no live arrivals for this stop now: 503, a bad answer or an
/// unknown stop.
class LlegadasUnavailable extends LlegadasException {
  const LlegadasUnavailable();
}

/// A stop's live arrivals. It sends only the stop's id.
abstract interface class LlegadasApi {
  /// The next live arrivals at [paraderoId], soonest first.
  Future<List<Llegada>> fetch(String paraderoId);
}

class HttpLlegadasApi implements LlegadasApi {
  HttpLlegadasApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<List<Llegada>> fetch(String paraderoId) async {
    final uri = Uri.parse(
      '$baseUrl/v1/paraderos/${Uri.encodeComponent(paraderoId)}/llegadas',
    );
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const LlegadasOffline();
    } on TimeoutException {
      throw const LlegadasOffline();
    } on http.ClientException {
      throw const LlegadasOffline();
    }
    if (response.statusCode != 200) throw const LlegadasUnavailable();
    try {
      return parseLlegadas(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const LlegadasUnavailable();
    }
  }
}
