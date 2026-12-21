import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'mercado_api.dart';
import 'sipsa_models.dart';

/// DANE SIPSA wholesale prices for towns other than Bogotá.
abstract interface class SipsaApi {
  /// The markets SIPSA reports, one entry per market.
  Future<List<MercadoSipsa>> mercados();

  /// The latest prices of the markets in the town with DIVIPOLA [municipio],
  /// or null when it has none.
  Future<PreciosSipsa?> precios(String municipio);

  /// The last market list read on this phone.
  List<MercadoSipsa>? mercadosGuardados();

  /// The last prices read on this phone for the town [municipio].
  PreciosSipsa? preciosGuardados(String municipio);
}

class HttpSipsaApi implements SipsaApi {
  HttpSipsaApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 15),
    this.preferences,
  }) : _client = client ?? http.Client();

  static const _clave = 'mirador.mercado.sipsa';
  static const _mercadosClave = '$_clave.mercados';

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;
  final SharedPreferences? preferences;

  @override
  Future<List<MercadoSipsa>> mercados() async {
    final texto = await _leer(Uri.parse('$baseUrl/v1/precios/sipsa/mercados'));
    final mercados = _mercados(texto);
    if (texto == null || mercados == null) throw const MercadoServerError();
    await preferences?.setString(_mercadosClave, texto);
    return mercados;
  }

  @override
  Future<PreciosSipsa?> precios(String municipio) async {
    final uri = Uri.parse(
      '$baseUrl/v1/precios/sipsa',
    ).replace(queryParameters: {'municipio': municipio});
    final texto = await _leer(uri);
    if (texto == null) return null;
    final precios = _precios(texto);
    if (precios == null) throw const MercadoServerError();
    await preferences?.setString('$_clave.$municipio', texto);
    return precios;
  }

  @override
  List<MercadoSipsa>? mercadosGuardados() =>
      _mercados(preferences?.getString(_mercadosClave));

  @override
  PreciosSipsa? preciosGuardados(String municipio) =>
      _precios(preferences?.getString('$_clave.$municipio'));

  static Object? _json(String? texto) {
    if (texto == null) return null;
    try {
      return jsonDecode(texto);
    } on FormatException {
      return null;
    }
  }

  static List<MercadoSipsa>? _mercados(String? texto) {
    final body = _json(texto);
    if (body is! Map) return null;
    final lista = body['mercados'];
    if (lista is! List) return null;
    return [for (final m in lista) ?MercadoSipsa.fromJson(m)];
  }

  static PreciosSipsa? _precios(String? texto) =>
      PreciosSipsa.fromJson(_json(texto));

  Future<String?> _leer(Uri uri) async {
    final http.Response response;
    try {
      response = await _client.get(uri).timeout(timeout);
    } on SocketException {
      throw const MercadoOffline();
    } on TimeoutException {
      throw const MercadoOffline();
    } on http.ClientException {
      throw const MercadoOffline();
    }
    if (response.statusCode == 404) return null;
    if (response.statusCode != 200) throw const MercadoServerError();
    try {
      return utf8.decode(response.bodyBytes);
    } on FormatException {
      throw const MercadoServerError();
    }
  }
}
