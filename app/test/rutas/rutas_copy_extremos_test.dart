import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/lugares/sitio.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/rutas/rutas_copy.dart';
import 'package:mirador/src/rutas/rutas_state.dart';

const sitio = Sitio(
  id: 'osm-n1',
  nombre: 'Clínica del Norte',
  tipo: 'hospital',
  punto: GeoPoint(4.65, -74.1),
);

const sinRutaAntes =
    'No encontramos una ruta en bus entre estos dos paraderos. Prueba con una '
    'estación o un paradero cercano.';
const sinRutaLugar =
    'No encontramos una ruta en bus para este viaje. Prueba con una '
    'estación o un paradero cercano.';
const aPieAntes = 'Estos paraderos están cerca. Llegas más rápido caminando.';
const fueraAntes =
    'Todavía no tenemos rutas para este paradero. Prueba con otro cercano.';
const mismoAntes = 'Ese es el paradero de donde sales. Elige otro destino.';

void main() {
  test('no sitio: the four messages are the ones of origin/main', () {
    const s = RutasState();
    expect(rutasSinRutaDe(s), sinRutaAntes);
    expect(rutasAPieDe(s), aPieAntes);
    expect(rutasFueraDe(s), fueraAntes);
    expect(rutasMismoParaderoDe(s), mismoAntes);
  });

  test('only «Desde» is a sitio: no route names the trip; walking wins and '
      'out of coverage keep the stop copy', () {
    const s = RutasState(desdeSitio: sitio);
    expect(rutasSinRutaDe(s), sinRutaLugar);
    expect(rutasAPieDe(s), aPieAntes);
    expect(rutasFueraDe(s), fueraAntes);
    expect(
      rutasMismoParaderoDe(s),
      'Clínica del Norte queda junto al paradero de donde sales. '
      'Llegas caminando.',
    );
  });

  test('only «Hasta» is a sitio: every message names the place', () {
    const s = RutasState(hastaSitio: sitio);
    expect(rutasSinRutaDe(s), sinRutaLugar);
    expect(
      rutasAPieDe(s),
      'Clínica del Norte está cerca. Llegas más rápido caminando.',
    );
    expect(
      rutasFueraDe(s),
      'Todavía no tenemos rutas cerca de Clínica del Norte. Prueba con una '
      'estación o un paradero cercano.',
    );
    expect(
      rutasMismoParaderoDe(s),
      'Clínica del Norte queda junto al paradero de donde sales. '
      'Llegas caminando.',
    );
  });

  test('both ends are sitios', () {
    const s = RutasState(desdeSitio: sitio, hastaSitio: sitio);
    expect(rutasSinRutaDe(s), sinRutaLugar);
    expect(
      rutasMismoParaderoDe(s),
      'Estos dos lugares quedan junto al mismo paradero. Llegas caminando.',
    );
  });
}
