import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:mirador/src/analitica/activa_ping.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late List<http.BaseRequest> sent;
  late SharedPreferences prefs;

  Future<ActivaPing> ping({
    required DateTime now,
    int status = 204,
    Object? error,
    Map<String, Object> saved = const {},
    Duration timeout = const Duration(seconds: 15),
    Completer<void>? hang,
  }) async {
    SharedPreferences.setMockInitialValues(saved);
    prefs = await SharedPreferences.getInstance();
    sent = [];
    return ActivaPing(
      prefs,
      client: MockClient((request) async {
        sent.add(request);
        if (hang != null) await hang.future;
        if (error != null) throw error;
        return http.Response('', status);
      }),
      now: () => now,
      timeout: timeout,
    );
  }

  test('a new month sends one empty ping and keeps the month', () async {
    final p = await ping(now: DateTime.utc(2026, 12, 3, 15));
    await p.sendIfNeeded();
    expect(sent, hasLength(1));
    expect(sent.single.method, 'POST');
    expect(
      sent.single.url.toString(),
      'https://api-mirador.cerkya.com/v1/activa',
    );
    expect(prefs.getString('mirador.activa_mes'), '2026-12');
  });

  test('the ping has no body and no identifying headers', () async {
    final p = await ping(
      now: DateTime.utc(2026, 12, 3, 15),
      saved: {'mirador.install_number': 'K7QP-3M9X'},
    );
    await p.sendIfNeeded();
    final request = sent.single as http.Request;
    expect(request.bodyBytes, isEmpty);
    expect(request.url.query, isEmpty);
    final headers = request.headers.keys.map((k) => k.toLowerCase()).toSet();
    expect(
      headers.difference({'content-length', 'content-type', 'user-agent'}),
      isEmpty,
    );
    expect(request.headers.values.join(), isNot(contains('K7QP')));
  });

  test('the same month sends nothing', () async {
    final p = await ping(
      now: DateTime.utc(2026, 12, 20, 15),
      saved: {'mirador.activa_mes': '2026-12'},
    );
    await p.sendIfNeeded();
    expect(sent, isEmpty);
    expect(prefs.getString('mirador.activa_mes'), '2026-12');
  });

  test('another month sends again and replaces the stored month', () async {
    final p = await ping(
      now: DateTime.utc(2027, 1, 2, 15),
      saved: {'mirador.activa_mes': '2026-12'},
    );
    await p.sendIfNeeded();
    expect(sent, hasLength(1));
    expect(prefs.getString('mirador.activa_mes'), '2027-01');
  });

  test('the month is the Bogota one', () async {
    final p = await ping(now: DateTime.utc(2026, 12, 1, 3));
    await p.sendIfNeeded();
    expect(prefs.getString('mirador.activa_mes'), '2026-11');
  });

  for (final status in [400, 404, 500, 503]) {
    test('a $status keeps the month so the next start retries', () async {
      final p = await ping(now: DateTime.utc(2026, 12, 3), status: status);
      await p.sendIfNeeded();
      expect(sent, hasLength(1));
      expect(prefs.getString('mirador.activa_mes'), isNull);
    });
  }

  test('a 200 also counts as sent', () async {
    final p = await ping(now: DateTime.utc(2026, 12, 3), status: 200);
    await p.sendIfNeeded();
    expect(prefs.getString('mirador.activa_mes'), '2026-12');
  });

  for (final error in <Object>[
    const SocketException('offline'),
    http.ClientException('boom'),
    StateError('odd'),
  ]) {
    test('${error.runtimeType} is swallowed and nothing is stored', () async {
      final p = await ping(now: DateTime.utc(2026, 12, 3), error: error);
      await p.sendIfNeeded();
      expect(prefs.getString('mirador.activa_mes'), isNull);
    });
  }

  test('a server that never answers times out without storing', () async {
    final hang = Completer<void>();
    final p = await ping(
      now: DateTime.utc(2026, 12, 3),
      hang: hang,
      timeout: const Duration(milliseconds: 20),
    );
    await p.sendIfNeeded();
    hang.complete();
    expect(prefs.getString('mirador.activa_mes'), isNull);
  });
}
