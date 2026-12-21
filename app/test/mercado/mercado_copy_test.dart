import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/mercado/mercado_copy.dart';

import 'fake_mercado_api.dart';

void main() {
  group('etiquetaFecha', () {
    test('says today when the bulletin is from today', () {
      expect(
        etiquetaFecha(DateTime(2026, 11, 30), DateTime(2026, 11, 30, 15)),
        'Precios de hoy, lunes 30 de nov.',
      );
    });

    test('explains weekends with the last bulletin date', () {
      expect(
        etiquetaFecha(DateTime(2026, 11, 27), DateTime(2026, 11, 28, 9)),
        'Precio del viernes 27 de nov. Corabastos no publica los fines de semana ni festivos.',
      );
      expect(
        etiquetaFecha(DateTime(2026, 11, 27), DateTime(2026, 11, 29, 9)),
        'Precio del viernes 27 de nov. Corabastos no publica los fines de semana ni festivos.',
      );
    });

    test('explains holidays too', () {
      expect(
        etiquetaFecha(DateTime(2026, 12, 7), DateTime(2026, 12, 8, 9)),
        'Precio del lunes 7 de dic. Corabastos no publica los fines de semana ni festivos.',
      );
    });

    test('only names the date on a weekday before the new bulletin', () {
      expect(
        etiquetaFecha(DateTime(2026, 11, 27), DateTime(2026, 11, 30, 7)),
        'Precio del viernes 27 de nov.',
      );
    });
  });

  test('pesos groups thousands with dots', () {
    expect(pesos(900), r'$900');
    expect(pesos(2250), r'$2.250');
    expect(pesos(1250000), r'$1.250.000');
  });

  test('nombreProducto writes the name in sentence case', () {
    expect(nombreProducto('TOMATE MILANO'), 'Tomate milano');
    expect(nombreProducto('ÑAME ESPINO'), 'Ñame espino');
  });

  group('precioTexto', () {
    test('shows the libra range from first quality to extra', () {
      expect(precioTexto(tomate), r'$2.000 a $2.250 la libra');
    });

    test('shows one libra price when both qualities match', () {
      expect(precioTexto(papa), r'$900 la libra');
    });

    test('falls back to the presentation price when there is no weight', () {
      expect(precioTexto(huevo), r'$15.000 por 30 unidades');
    });
  });

  test('precioHablado says pesos instead of the sign', () {
    expect(
      precioHablado(tomate),
      'Tomate milano: de 2.000 a 2.250 pesos la libra.',
    );
    expect(
      precioHablado(huevo),
      'Huevo rojo aa: 15.000 pesos por 30 unidades.',
    );
  });

  test('variacionTexto names the trend in words', () {
    expect(variacionTexto(tomate.variacion), 'Bajó');
    expect(variacionTexto(papa.variacion), 'Subió');
    expect(variacionTexto(huevo.variacion), 'Sin cambio');
  });
}
