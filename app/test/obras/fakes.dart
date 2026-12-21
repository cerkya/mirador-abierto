import 'package:mirador/src/obras/obra.dart';
import 'package:mirador/src/obras/obra_seguida.dart';
import 'package:mirador/src/obras/obras_api.dart';
import 'package:mirador/src/obras/obras_seguidas.dart';
import 'package:mirador/src/obras/plata.dart';

const puente = Obra(
  id: 'CO1.PCCNTR.1',
  objeto: 'CONSTRUCCIÓN DEL PUENTE PEATONAL DE LA CALLE 60',
  entidad: 'ALCALDÍA DE IBAGUÉ',
  ciudad: 'Ibagué',
  departamento: 'Tolima',
  estado: 'En ejecución',
  valor: 1000000,
  pagado: 250000,
  inicio: '2026-02-01',
  fin: '2026-12-15',
  contratista: 'PUENTES SAS',
  url: 'https://community.secop.gov.co/Public/Tendering/1',
);

const plataIbague = Plata(
  ciudad: 'Ibagué',
  departamento: 'Tolima',
  anio: 2026,
  total: 693709121468,
  contratos: 9413,
  porTipo: [
    PlataGrupo(nombre: 'Prestación de servicios', total: 5000, contratos: 3),
  ],
  porEntidad: [
    PlataGrupo(nombre: 'ALCALDIA DE IBAGUE', total: 9000, contratos: 4),
  ],
  mayores: [
    PlataContrato(
      id: 'CO1.PCCNTR.9',
      objeto: 'SUMINISTRO DE ALIMENTOS ESCOLARES',
      valor: 123456789,
      entidad: 'ALCALDIA DE IBAGUE',
      contratista: 'ALIMENTOS SAS',
      firma: '2026-03-01',
      url: 'https://community.secop.gov.co/Public/Tendering/9',
    ),
  ],
  otras: ['Ibagué rural'],
);

const colegio = Obra(
  id: 'CO1.PCCNTR.2',
  objeto: 'MEJORAMIENTO DEL COLEGIO SAN SIMÓN',
  ciudad: 'Ibagué',
  departamento: 'Tolima',
  estado: 'Modificado',
);

class FakeObrasApi implements ObrasApi {
  Future<List<Obra>> Function(String ciudad, String? palabra) onBuscar =
      (_, _) async => const [];
  Future<List<Obra>> Function(List<String> ids) onRefrescar = (_) async =>
      const [];
  Future<Plata?> Function(String ciudad) onPlata = (_) async => null;
  final platas = <String>[];
  final buscadas = <(String, String?)>[];
  final refrescadas = <List<String>>[];

  @override
  Future<List<Obra>> buscar(String ciudad, {String? palabra}) {
    buscadas.add((ciudad, palabra));
    return onBuscar(ciudad, palabra);
  }

  @override
  Future<Plata?> plata(String ciudad) {
    platas.add(ciudad);
    return onPlata(ciudad);
  }

  @override
  Future<List<Obra>> refrescar(List<String> ids) {
    refrescadas.add(ids);
    return onRefrescar(ids);
  }
}

class MemoryObrasSeguidasStore implements ObrasSeguidasStore {
  MemoryObrasSeguidasStore([this.obras = const []]);

  List<ObraSeguida> obras;

  @override
  Future<List<ObraSeguida>> leer() async => obras;

  @override
  Future<void> guardar(List<ObraSeguida> obras) async => this.obras = obras;
}
