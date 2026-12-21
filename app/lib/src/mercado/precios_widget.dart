import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'mercado_copy.dart';
import 'precio_models.dart';

const _maxLineas = 4;

/// What the home screen widget shows: ready-made Spanish lines.
typedef ContenidoWidget = ({String titulo, String fecha, List<String> lineas});

/// The prices for the home screen: what moved first, then the rest, one line
/// per product.
ContenidoWidget contenidoWidget(Boletin boletin) {
  final movidos = [
    for (final p in boletin.items)
      if (p.variacion == Variacion.sube || p.variacion == Variacion.baja) p,
  ];
  final productos = <String>{};
  final lineas = <String>[];
  for (final p in [...movidos, ...boletin.items]) {
    if (lineas.length == _maxLineas) break;
    final precio = precioTexto(p);
    if (precio.isEmpty || !productos.add(p.producto)) continue;
    final cambio = switch (p.variacion) {
      Variacion.sube || Variacion.baja => ' · ${variacionTexto(p.variacion)}',
      _ => '',
    };
    lineas.add('${nombreProducto(p.producto)}: $precio$cambio');
  }
  return (
    titulo: 'Precios de Corabastos',
    fecha: 'Boletín del ${diaBoletin(boletin.fecha)}',
    lineas: lineas,
  );
}

/// The prices widget on the phone's home screen.
abstract interface class PreciosWidget {
  Future<void> mostrar(Boletin boletin);
}

/// For phones without a home screen widget.
class SinPreciosWidget implements PreciosWidget {
  const SinPreciosWidget();

  @override
  Future<void> mostrar(Boletin boletin) async {}
}

/// Saves the widget text where the Android widget reads it, then asks it to
/// redraw.
class AndroidPreciosWidget implements PreciosWidget {
  AndroidPreciosWidget(
    this._preferences, {
    this._channel = const MethodChannel('com.cerkya.mirador/widget'),
  });

  /// Android reads it as `flutter.mirador.widget` in `FlutterSharedPreferences`.
  static const clave = 'mirador.widget';

  final SharedPreferences _preferences;
  final MethodChannel _channel;

  @override
  Future<void> mostrar(Boletin boletin) async {
    final c = contenidoWidget(boletin);
    await _preferences.setString(
      clave,
      jsonEncode({'titulo': c.titulo, 'fecha': c.fecha, 'lineas': c.lineas}),
    );
    try {
      await _channel.invokeMethod<void>('actualizar');
    } on PlatformException {
      return;
    } on MissingPluginException {
      return;
    }
  }
}
