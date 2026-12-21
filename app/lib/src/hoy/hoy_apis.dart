import 'dart:convert';

import 'package:http/http.dart' as http;

import 'aire.dart';
import 'hoy_http.dart';
import 'pico_y_placa.dart';

/// The latest air readings, as the app needs them. It sends nothing about the
/// person.
abstract interface class AireApi {
  /// Every station with its latest reading.
  Future<List<AireEstacion>> estaciones();
}

class HttpAireApi implements AireApi {
  HttpAireApi({
    http.Client? client,
    String baseUrl = miradorApiBase,
    Duration timeout = const Duration(seconds: 15),
  }) : _http = HoyHttp(client: client, baseUrl: baseUrl, timeout: timeout);

  final HoyHttp _http;

  @override
  Future<List<AireEstacion>> estaciones() async {
    final response = await _http.get('/v1/aire');
    if (response.statusCode != 200) throw const HoyServerError();
    try {
      final estaciones = parseAire(jsonDecode(utf8.decode(response.bodyBytes)));
      if (estaciones.isEmpty) throw const HoyServerError();
      return estaciones;
    } on FormatException {
      throw const HoyServerError();
    }
  }
}

/// The free wifi file download, as the app needs it.
abstract interface class WifiApi {
  /// Asks for the file, sending [etag] so an unchanged one is not sent again.
  Future<HoyFileResponse> fetch({String? etag});
}

class HttpWifiApi implements WifiApi {
  HttpWifiApi({
    http.Client? client,
    String baseUrl = miradorApiBase,
    Duration timeout = const Duration(seconds: 60),
  }) : _http = HoyHttp(client: client, baseUrl: baseUrl, timeout: timeout);

  final HoyHttp _http;

  @override
  Future<HoyFileResponse> fetch({String? etag}) =>
      _http.getFile('/v1/wifi', etag: etag);
}

/// The places file download, as the app needs it. It sends nothing about the
/// person: no query, no body, and no header but If-None-Match.
abstract interface class LugaresApi {
  /// Asks for the file, sending [etag] so an unchanged one is not sent again.
  Future<HoyFileResponse> fetch({String? etag});
}

class HttpLugaresApi implements LugaresApi {
  HttpLugaresApi({
    http.Client? client,
    String baseUrl = miradorApiBase,
    Duration timeout = const Duration(seconds: 60),
  }) : _http = HoyHttp(client: client, baseUrl: baseUrl, timeout: timeout);

  final HoyHttp _http;

  @override
  Future<HoyFileResponse> fetch({String? etag}) =>
      _http.getFile('/v1/lugares', etag: etag);
}

/// The dollar and interest ceilings file download, as the app needs it.
abstract interface class DineroApi {
  /// Asks for the file, sending [etag] so an unchanged one is not sent again.
  Future<HoyFileResponse> fetch({String? etag});
}

class HttpDineroApi implements DineroApi {
  HttpDineroApi({
    http.Client? client,
    String baseUrl = miradorApiBase,
    Duration timeout = const Duration(seconds: 15),
  }) : _http = HoyHttp(client: client, baseUrl: baseUrl, timeout: timeout);

  final HoyHttp _http;

  @override
  Future<HoyFileResponse> fetch({String? etag}) =>
      _http.getFile('/v1/dinero', etag: etag);
}

/// The rules as the server sent them and the text to keep on the phone.
typedef ReglasDescargadas = ({ReglasPicoYPlaca reglas, String texto});

/// The server holds no pico y placa rules for the town asked for (404
/// `sin_datos`).
class PicoYPlacaSinDatos implements Exception {
  const PicoYPlacaSinDatos();
}

/// The pico y placa rules download, as the app needs it.
abstract interface class PicoYPlacaApi {
  /// The current rules of the town with DIVIPOLA [municipio], or Bogotá's when
  /// it is null. Throws [PicoYPlacaSinDatos] when the server has none for it.
  Future<ReglasDescargadas> reglas({String? municipio});
}

class HttpPicoYPlacaApi implements PicoYPlacaApi {
  HttpPicoYPlacaApi({
    http.Client? client,
    String baseUrl = miradorApiBase,
    Duration timeout = const Duration(seconds: 15),
  }) : _http = HoyHttp(client: client, baseUrl: baseUrl, timeout: timeout);

  final HoyHttp _http;

  static const _bogota = '11001';

  @override
  Future<ReglasDescargadas> reglas({String? municipio}) async {
    final codigo = municipio == _bogota ? null : municipio;
    final otro = codigo != null;
    final response = await _http.get(
      codigo == null
          ? '/v1/pico-y-placa'
          : '/v1/pico-y-placa?municipio=${Uri.encodeQueryComponent(codigo)}',
    );
    try {
      final texto = utf8.decode(response.bodyBytes);
      if (response.statusCode == 404 && otro && _sinDatos(texto)) {
        throw const PicoYPlacaSinDatos();
      }
      if (response.statusCode != 200) throw const HoyServerError();
      final reglas = parseReglas(jsonDecode(texto));
      if (otro &&
          reglas.municipio != codigo &&
          !reglas.municipios.contains(codigo)) {
        throw const HoyServerError();
      }
      return (reglas: reglas, texto: texto);
    } on FormatException {
      throw const HoyServerError();
    }
  }

  static bool _sinDatos(String texto) {
    try {
      final json = jsonDecode(texto);
      return json is Map && json['error'] == 'sin_datos';
    } on FormatException {
      return false;
    }
  }
}
