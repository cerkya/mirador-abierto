import 'mercado_copy.dart';
import 'sipsa_models.dart';

const sipsaEncabezado = 'Mercado';
const sipsaNota =
    'Precio promedio por kilo en el mercado mayorista. '
    'En la tienda suele ser más caro.';
const sipsaPrompt = 'Escribe un producto para oír su precio por kilo.';
const sipsaBuscar = 'Buscar un producto';
const sipsaBuscarEjemplo = 'Ej.: papa, cebolla, tomate';
const sipsaReintentar = 'Intentar otra vez';

/// The header line under Mercado for the market town [municipio].
String sipsaTitulo(String municipio) => 'Precios mayoristas en $municipio';

/// Names the source, the market [plaza] and its date.
String sipsaFuente(PlazaSipsa plaza) {
  final linea =
      'Fuente: DANE - SIPSA. ${plaza.fuente}, ${diaBoletin(plaza.fecha)}';
  return linea.endsWith('.') ? linea : '$linea.';
}

/// Says plainly that [elegido] has no market and [mercado] is shown instead.
String sipsaCercano(String elegido, String mercado) =>
    '$elegido no tiene mercado mayorista en el SIPSA. '
    'Te mostramos $mercado, el más cercano.';

/// No recent prices for the market town [municipio], when it is known.
String sipsaVacio(String? municipio) => municipio == null
    ? 'No hay precios recientes del DANE - SIPSA. Intenta más tarde.'
    : 'No hay precios recientes del DANE - SIPSA para $municipio. '
          'Intenta más tarde.';

String sipsaSinCoincidencia(String query) =>
    'No encontramos “$query” en los precios del SIPSA.';

/// The average price, as in `$1.350 el kilo`.
String sipsaPromedio(ProductoSipsa p) => '${pesos(p.promedioKg)} el kilo';

/// The lowest to highest price, or null when DANE did not publish both.
String? sipsaRango(ProductoSipsa p) {
  final minimo = p.minimoKg;
  final maximo = p.maximoKg;
  if (minimo == null || maximo == null) return null;
  return 'De ${pesos(minimo)} a ${pesos(maximo)} el kilo';
}

/// The price as Escuchar reads it.
String sipsaHablado(ProductoSipsa p) =>
    '${p.articulo}: ${pesos(p.promedioKg).substring(1)} pesos el kilo.';

/// The Hoy row line: the average price in the market town [municipio], with
/// the source.
String sipsaHoy(ProductoSipsa p, String municipio) =>
    '${sipsaPromedio(p)} en $municipio · DANE - SIPSA';
