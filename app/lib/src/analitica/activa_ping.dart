import 'dart:async';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// The monthly "I'm active" ping that counts installs. It carries no body,
/// no install number and ignores the analytics consent: the server only adds
/// 1 to the month's counter.
class ActivaPing {
  /// Creates the ping on top of [_prefs], which remembers the month sent.
  ActivaPing(
    this._prefs, {
    http.Client? client,
    DateTime Function()? now,
    this.baseUrl = 'https://api-mirador.cerkya.com',
    this.timeout = const Duration(seconds: 15),
  }) : _client = client ?? http.Client(),
       _now = now ?? DateTime.now;

  static const _key = 'mirador.activa_mes';
  static const _bogota = Duration(hours: -5);

  final SharedPreferences _prefs;
  final http.Client _client;
  final DateTime Function() _now;
  final String baseUrl;
  final Duration timeout;

  /// Sends the ping when this month was not sent yet. Any failure is
  /// swallowed and the next start tries again.
  Future<void> sendIfNeeded() async {
    final month = _month(_now());
    if (_prefs.getString(_key) == month) return;
    try {
      final response = await _client
          .post(Uri.parse('$baseUrl/v1/activa'))
          .timeout(timeout);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        await _prefs.setString(_key, month);
      }
    } catch (_) {
      return;
    }
  }

  static String _month(DateTime now) {
    final local = now.toUtc().add(_bogota);
    return '${local.year}-${local.month.toString().padLeft(2, '0')}';
  }
}
