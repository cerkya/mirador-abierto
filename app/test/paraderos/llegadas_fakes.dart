import 'package:mirador/src/paraderos/llegadas_api.dart';
import 'package:mirador/src/paraderos/llegadas_models.dart';

import 'salidas_fakes.dart';

Llegada llegada(String ruta, String hacia, int minutos) => Llegada(
  ruta: ruta,
  hacia: hacia,
  minutos: minutos,
  llega: ahora.add(Duration(minutes: minutos)),
);

class FakeLlegadasApi implements LlegadasApi {
  FakeLlegadasApi(this.onFetch);

  Future<List<Llegada>> Function(String id) onFetch;
  final asked = <String>[];

  @override
  Future<List<Llegada>> fetch(String paraderoId) {
    asked.add(paraderoId);
    return onFetch(paraderoId);
  }
}
