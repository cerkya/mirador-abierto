import 'dart:convert';

import 'package:flutter/painting.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:mirador/src/clinicas/clinica.dart';
import 'package:mirador/src/clinicas/clinicas_api.dart';

const urlReps =
    'https://prestadores.minsalud.gov.co/habilitacion/consultas/habilitados_reps.aspx';

const sanRafael = Clinica(
  id: '910010001901',
  prestador: 'E.S.E. HOSPITAL SAN RAFAEL DE LETICIA',
  sede: 'E.S.E. HOSPITAL SAN RAFAEL',
  nit: '838000096',
  direccion: 'CRA 10 # 13-78',
  municipio: 'LETICIA',
  departamento: 'Amazonas',
  clase: 'Instituciones Prestadoras de Servicios de Salud - IPS',
  naturaleza: 'Pública',
  ese: true,
);

const anaRuiz = Clinica(
  id: '910010001701',
  prestador: 'ANA MARIA RUIZ',
  municipio: 'LETICIA',
  departamento: 'Amazonas',
  clase: 'Profesional Independiente',
  naturaleza: 'Privada',
);

BusquedaClinicas busqueda(List<Clinica> resultados) => BusquedaClinicas(
  fechaCorte: '2026-03-12',
  urlReps: urlReps,
  resultados: resultados,
);

class FakeClinicasApi implements ClinicasApi {
  Future<BusquedaClinicas> Function(String q, String? municipio) onBuscar =
      (_, _) async => busqueda(const []);
  final buscadas = <(String, String?)>[];

  @override
  Future<BusquedaClinicas> buscar(String q, {String? municipio}) {
    buscadas.add((q, municipio));
    return onBuscar(q, municipio);
  }
}

const conUbicacion = Clinica(
  id: '110010000001',
  prestador: 'CLINICA DEL COUNTRY',
  sede: 'SEDE PRINCIPAL',
  direccion: 'CRA 16 # 82-57',
  municipio: 'BOGOTA',
  departamento: 'Bogotá D.C.',
  clase: 'Instituciones Prestadoras de Servicios de Salud - IPS',
  naturaleza: 'Privada',
  latitud: 4.6697,
  longitud: -74.0556,
  telefono: '6017000000',
);

const soloDireccion = Clinica(
  id: '110010000002',
  prestador: 'CENTRO MEDICO NORTE',
  direccion: 'CALLE 100 # 15-20',
  municipio: 'BOGOTA',
  departamento: 'Bogotá D.C.',
);

const _whiteTilePng =
    'iVBORw0KGgoAAAANSUhEUgAAAQAAAAEAAQMAAABmvDolAAAAAXNSR0IB2cksfwAAAAlwSFlz'
    'AAALEwAACxMBAJqcGAAAAANQTFRF////p8QbyAAAAB9JREFUeJztwQENAAAAwqD3T20ON6AA'
    'AAAAAAAAAL4NIQAAAfFnIe4AAAAASUVORK5CYII=';

class FakeTileProvider extends TileProvider {
  @override
  ImageProvider<Object> getImage(
    TileCoordinates coordinates,
    TileLayer options,
  ) => MemoryImage(base64Decode(_whiteTilePng));
}
