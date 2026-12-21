import 'package:mirador/src/paraderos/novedades_api.dart';
import 'package:mirador/src/paraderos/novedades_models.dart';

const cierre = Novedad(
  titulo: 'Estación Calle 72 cerrada',
  detalle: 'Por obras, usa la estación Calle 76.',
  efecto: 'NO_SERVICE',
  rutas: [],
);

const desvio = Novedad(
  titulo: 'Desvío de la ruta D20',
  efecto: 'DETOUR',
  rutas: ['C15', 'D20'],
);

class FakeNovedadesApi implements NovedadesApi {
  FakeNovedadesApi(this.onFetch);

  Future<List<Novedad>> Function(String id) onFetch;
  final asked = <String>[];

  @override
  Future<List<Novedad>> fetch(String paraderoId) {
    asked.add(paraderoId);
    return onFetch(paraderoId);
  }
}
