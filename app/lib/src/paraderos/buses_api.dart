import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'buses_models.dart';

sealed class BusesException implements Exception {
  const BusesException();
}

/// The phone could not reach the server.
class BusesOffline extends BusesException {
  const BusesOffline();
}

/// The server has no bus positions for this stop now: 503, a bad answer or
/// an unknown stop.
class BusesUnavailable extends BusesException {
  const BusesUnavailable();
}

/// Where a route's buses heading to a stop are. It sends only the stop's id
/// and the route code.
abstract interface class BusesApi {
  /// The buses of [ruta] still heading to [paraderoId], nearest first.
  Future<List<BusEnCamino>> fetch(String paraderoId, String ruta);
}

class HttpBusesApi implements BusesApi {
  HttpBusesApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 8),
  }) : _client = client ?? http.Client();

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<List<BusEnCamino>> fetch(String paraderoId, String ruta) async {
    final uri = Uri.parse(
      '$baseUrl/v1/paraderos/${Uri.encodeComponent(paraderoId)}/buses',
    ).replace(queryParameters: {'ruta': ruta});
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const BusesOffline();
    } on TimeoutException {
      throw const BusesOffline();
    } on http.ClientException {
      throw const BusesOffline();
    }
    if (response.statusCode != 200) throw const BusesUnavailable();
    try {
      return parseBuses(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const BusesUnavailable();
    }
  }
}
