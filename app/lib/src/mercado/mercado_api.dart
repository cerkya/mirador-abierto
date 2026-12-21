import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'precio_models.dart';

/// Today's wholesale prices, as the Mercado tab needs them.
abstract interface class MercadoApi {
  /// The latest Corabastos bulletin, or null before the first import.
  Future<Boletin?> boletin();
}

sealed class MercadoException implements Exception {
  const MercadoException({this.guardado});

  /// The last bulletin read on this phone, when there is one.
  final Boletin? guardado;
}

/// The phone could not reach the server.
class MercadoOffline extends MercadoException {
  const MercadoOffline({super.guardado});
}

/// The server answered with an error or something unreadable.
class MercadoServerError extends MercadoException {
  const MercadoServerError({super.guardado});
}

class HttpMercadoApi implements MercadoApi {
  HttpMercadoApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 15),
    this.preferences,
  }) : _client = client ?? http.Client();

  static const _guardadoKey = 'mirador.mercado.boletin';

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;
  final SharedPreferences? preferences;

  Boletin? _guardado() {
    final saved = preferences?.getString(_guardadoKey);
    if (saved == null) return null;
    try {
      final body = jsonDecode(saved);
      return body is Map
          ? Boletin.fromJson(body.cast<String, Object?>())
          : null;
    } on Object {
      return null;
    }
  }

  @override
  Future<Boletin?> boletin() async {
    try {
      return await _descargar();
    } on MercadoOffline {
      throw MercadoOffline(guardado: _guardado());
    } on MercadoServerError {
      throw MercadoServerError(guardado: _guardado());
    }
  }

  Future<Boletin?> _descargar() async {
    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('$baseUrl/v1/precios'))
          .timeout(timeout);
    } on SocketException {
      throw const MercadoOffline();
    } on TimeoutException {
      throw const MercadoOffline();
    } on http.ClientException {
      throw const MercadoOffline();
    }
    if (response.statusCode != 200) throw const MercadoServerError();
    try {
      final text = utf8.decode(response.bodyBytes);
      final body = jsonDecode(text);
      if (body is Map) {
        final boletin = Boletin.fromJson(body.cast<String, Object?>());
        await preferences?.setString(_guardadoKey, text);
        return boletin;
      }
    } on FormatException {
      throw const MercadoServerError();
    }
    throw const MercadoServerError();
  }
}
