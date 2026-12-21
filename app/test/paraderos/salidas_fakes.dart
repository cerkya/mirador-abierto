import 'package:mirador/src/paraderos/salidas_api.dart';
import 'package:mirador/src/paraderos/salidas_models.dart';

final ahora = DateTime(2026, 12, 2, 15, 0);

DateTime a(int hora, int minuto) => DateTime(2026, 12, 2, hora, minuto);

String iso(DateTime t) => t.toUtc().toIso8601String();

RutaSalidas ruta(String ruta, String hacia, List<DateTime> salidas) =>
    RutaSalidas(ruta: ruta, hacia: hacia, salidas: salidas);

class FakeSalidasApi implements SalidasApi {
  FakeSalidasApi(this.onFetch);

  Future<List<RutaSalidas>> Function(String id) onFetch;
  final asked = <String>[];

  @override
  Future<List<RutaSalidas>> fetch(String paraderoId) {
    asked.add(paraderoId);
    return onFetch(paraderoId);
  }
}
