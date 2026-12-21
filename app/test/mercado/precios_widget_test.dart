import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/precio_models.dart';
import 'package:mirador/src/mercado/precios_widget.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_mercado_api.dart';

Precio _precio(String producto, {Variacion? variacion, num libra = 1000}) =>
    Precio(
      producto: producto,
      presentacion: 'KILO',
      cantidad: 1,
      precioExtra: libra * 2,
      precioPrimera: libra * 2,
      libraExtra: libra,
      libraPrimera: libra,
      variacion: variacion,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('contenidoWidget', () {
    test('titles the prices and dates them by the bulletin day', () {
      final c = contenidoWidget(boletinDel('2026-11-30'));
      expect(c.titulo, 'Precios de Corabastos');
      expect(c.fecha, 'Boletín del lunes 30 de nov.');
    });

    test('lists what moved first, then the rest, in bulletin order', () {
      final c = contenidoWidget(boletinDel('2026-11-30'));
      expect(c.lineas, [
        r'Tomate milano: $2.000 a $2.250 la libra · Bajó',
        r'Papa pastusa: $900 la libra · Subió',
        r'Huevo rojo aa: $15.000 por 30 unidades',
      ]);
    });

    test('shows at most four products, one line each', () {
      final c = contenidoWidget(
        Boletin(
          fecha: DateTime(2026, 11, 30),
          items: [
            _precio('ARVEJA'),
            _precio('ARVEJA', libra: 2000),
            _precio('BANANO', variacion: Variacion.sube),
            _precio('CEBOLLA'),
            _precio('FRIJOL'),
            _precio('LULO', variacion: Variacion.baja),
          ],
        ),
      );
      expect(c.lineas, [
        r'Banano: $1.000 la libra · Subió',
        r'Lulo: $1.000 la libra · Bajó',
        r'Arveja: $1.000 la libra',
        r'Cebolla: $1.000 la libra',
      ]);
    });

    test('skips a product without a price', () {
      final c = contenidoWidget(
        Boletin(
          fecha: DateTime(2026, 11, 30),
          items: const [
            Precio(
              producto: 'MORA',
              presentacion: 'KILO',
              cantidad: 1,
              precioExtra: null,
              precioPrimera: null,
              libraExtra: null,
              libraPrimera: null,
              variacion: Variacion.sube,
            ),
          ],
        ),
      );
      expect(c.lineas, isEmpty);
    });
  });

  group('AndroidPreciosWidget', () {
    const channel = MethodChannel('com.cerkya.mirador/widget');
    late List<MethodCall> calls;

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      calls = [];
    });

    tearDown(
      () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null),
    );

    void responder(Future<Object?> Function(MethodCall) handler) =>
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(channel, (call) {
              calls.add(call);
              return handler(call);
            });

    test('saves the text for the home screen and asks it to redraw', () async {
      responder((_) async => null);
      final prefs = await SharedPreferences.getInstance();
      await AndroidPreciosWidget(prefs).mostrar(boletinDel('2026-11-30'));
      final guardado =
          jsonDecode(prefs.getString(AndroidPreciosWidget.clave)!)
              as Map<String, Object?>;
      expect(guardado, {
        'titulo': 'Precios de Corabastos',
        'fecha': 'Boletín del lunes 30 de nov.',
        'lineas': contenidoWidget(boletinDel('2026-11-30')).lineas,
      });
      expect(calls.map((c) => c.method), ['actualizar']);
    });

    test('keeps the saved text when the phone cannot redraw', () async {
      responder((_) async => throw PlatformException(code: 'x'));
      final prefs = await SharedPreferences.getInstance();
      await AndroidPreciosWidget(prefs).mostrar(boletinDel('2026-11-30'));
      expect(prefs.getString(AndroidPreciosWidget.clave), isNotNull);
    });

    test('ignores a phone without the widget', () async {
      final prefs = await SharedPreferences.getInstance();
      await AndroidPreciosWidget(prefs).mostrar(boletinDel('2026-11-30'));
      expect(prefs.getString(AndroidPreciosWidget.clave), isNotNull);
    });
  });
}
