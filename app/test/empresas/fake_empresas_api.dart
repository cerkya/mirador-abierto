import 'package:mirador/src/empresas/empresa_models.dart';
import 'package:mirador/src/empresas/empresas_api.dart';

class FakeEmpresasApi implements EmpresasApi {
  Future<List<Empresa>> Function(String q) onBuscar = (_) async => const [];
  Future<Verificacion> Function(String nit) onVerificar = (_) async =>
      const Verificacion(veredicto: Veredicto.none, fuentes: []);
  final searches = <String>[];
  final verifications = <String>[];

  @override
  Future<List<Empresa>> buscar(String q) {
    searches.add(q);
    return onBuscar(q);
  }

  @override
  Future<Verificacion> verificar(String nit) {
    verifications.add(nit);
    return onVerificar(nit);
  }
}

const bancolombia = Empresa(
  nit: '890903938',
  dv: '8',
  nombre: 'BANCOLOMBIA S.A.',
  ciudad: 'Medellín',
  desde: 1944,
  estado: 'activa',
  renovado: true,
);

const otraEmpresa = Empresa(
  nit: '900123456',
  nombre: 'BANCOLOMBIA SEGUROS',
  ciudad: 'Bogotá',
  desde: 2010,
);

const seisFuentes = [
  Fuente(
    id: 'rues',
    nombre: 'RUES · Cámara de Comercio',
    estado: FuenteEstado.ok,
    detalle: 'Matrícula activa y renovada.',
  ),
  Fuente(
    id: 'sfc',
    nombre: 'Superfinanciera',
    estado: FuenteEstado.ok,
    detalle: 'Entidad vigilada.',
  ),
  Fuente(
    id: 'supersolidaria',
    nombre: 'Supersolidaria',
    estado: FuenteEstado.pendiente,
    detalle: 'texto interno',
  ),
  Fuente(id: 'fogafin', nombre: 'Fogafín', estado: FuenteEstado.pendiente),
  Fuente(id: 'sic', nombre: 'SIC · sanciones', estado: FuenteEstado.pendiente),
  Fuente(
    id: 'secop',
    nombre: 'SECOP · multas',
    estado: FuenteEstado.noAparece,
    detalle: 'Sin multas registradas.',
  ),
];

Verificacion verificacionDe(Veredicto veredicto, {Empresa? empresa}) =>
    Verificacion(
      veredicto: veredicto,
      fuentes: seisFuentes,
      empresa: empresa ?? bancolombia,
    );
