import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'obra.dart';
import 'plata.dart';

/// Public works from the Mirador API.
abstract interface class ObrasApi {
  /// Works of the towns whose name starts with [ciudad], optionally only
  /// those whose description has [palabra].
  Future<List<Obra>> buscar(String ciudad, {String? palabra});

  /// The current state of the works with these [ids].
  Future<List<Obra>> refrescar(List<String> ids);

  /// What the local entities of [ciudad] contracted this year, or null when
  /// no town matches.
  Future<Plata?> plata(String ciudad);
}

sealed class ObrasException implements Exception {
  const ObrasException();
}

/// The phone could not reach the server.
class ObrasOffline extends ObrasException {
  const ObrasOffline();
}

/// The server answered with an error or something unreadable.
class ObrasServerError extends ObrasException {
  const ObrasServerError();
}

class HttpObrasApi implements ObrasApi {
  HttpObrasApi({
    http.Client? client,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client();

  /// The most ids the API refreshes in one request.
  static const maxIds = 50;

  final http.Client _client;
  final String baseUrl;
  final Duration timeout;

  @override
  Future<List<Obra>> buscar(String ciudad, {String? palabra}) => _pedir({
    'ciudad': ciudad,
    if (palabra != null && palabra.isNotEmpty) 'q': palabra,
  });

  @override
  Future<List<Obra>> refrescar(List<String> ids) async {
    final obras = <Obra>[];
    for (var i = 0; i < ids.length; i += maxIds) {
      final lote = ids.sublist(i, (i + maxIds).clamp(0, ids.length));
      obras.addAll(await _pedir({'ids': lote.join(',')}));
    }
    return obras;
  }

  @override
  Future<Plata?> plata(String ciudad) async {
    final body = await _get('/v1/plata', {'ciudad': ciudad});
    if (body is! Map || !body.containsKey('plata')) {
      throw const ObrasServerError();
    }
    final raw = body['plata'];
    if (raw == null) return null;
    final plata = Plata.tryFromJson(raw, otras: body['otras']);
    if (plata == null) throw const ObrasServerError();
    return plata;
  }

  Future<List<Obra>> _pedir(Map<String, String> query) async {
    final body = await _get('/v1/obras', query);
    final resultados = body is Map ? body['resultados'] : null;
    if (resultados is! List) throw const ObrasServerError();
    return [for (final raw in resultados) ?Obra.tryFromJson(raw)];
  }

  Future<Object?> _get(String path, Map<String, String> query) async {
    final http.Response response;
    try {
      response = await _client
          .get(Uri.parse('$baseUrl$path').replace(queryParameters: query))
          .timeout(timeout);
    } on SocketException {
      throw const ObrasOffline();
    } on TimeoutException {
      throw const ObrasOffline();
    } on http.ClientException {
      throw const ObrasOffline();
    }
    if (response.statusCode != 200) throw const ObrasServerError();
    try {
      return jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const ObrasServerError();
    }
  }
}
