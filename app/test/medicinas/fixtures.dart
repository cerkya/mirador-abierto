import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:mirador/src/medicinas/medicina_catalog.dart';
import 'package:mirador/src/medicinas/medicina_catalog_api.dart';
import 'package:mirador/src/medicinas/medicina_models.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/medicinas/registro_ocr.dart';

const losartanJson = {
  'registro': 'INVIMA 2019M-0012345-R1',
  'producto': 'LOSARTÁN POTÁSICO 50 MG TABLETAS',
  'titular': 'LABORATORIOS GENFAR S.A.',
  'estado': 'vigente',
  'vence': '2097-03-12',
  'principios': ['LOSARTAN POTASICO'],
  'forma': 'TABLETA',
  'via': 'ORAL',
  'presentaciones': ['CAJA X 30 TABLETAS', 'CAJA X 60 TABLETAS'],
};

const acetaminofenJson = {
  'registro': 'INVIMA 2020M-0001111-R2',
  'producto': 'ACETAMINOFÉN MK 500 MG',
  'titular': 'TECNOQUIMICAS S.A.',
  'estado': 'vigente',
  'vence': '2096-12-01',
  'principios': ['ACETAMINOFEN'],
  'forma': 'TABLETA',
  'via': 'ORAL',
  'presentaciones': ['CAJA X 100 TABLETAS'],
};

const cafiaspirinaJson = {
  'registro': 'INVIMA 2008M-0007777',
  'producto': 'CAFIASPIRINA',
  'titular': 'BAYER S.A.',
  'estado': 'vencido',
  'vence': '2023-05-01',
  'principios': ['ACIDO ACETILSALICILICO', 'CAFEINA'],
  'forma': 'TABLETA',
  'via': 'ORAL',
  'presentaciones': <String>[],
};

const raroJson = {
  'registro': 'INVIMA 2015M-0003333-R1',
  'producto': 'PRODUCTO RARO',
  'titular': 'RARO LTDA',
  'estado': 'otro',
  'vence': null,
  'principios': ['SUSTANCIA RARA'],
  'forma': 'SOLUCION',
  'via': 'TOPICA',
  'presentaciones': <String>[],
};

const sampleItems = [
  losartanJson,
  acetaminofenJson,
  cafiaspirinaJson,
  raroJson,
];

Uint8List catalogBytes(
  List<Map<String, Object?>> items, {
  String generado = '2026-11-29',
}) => Uint8List.fromList(
  utf8.encode(jsonEncode({'generado': generado, 'items': items})),
);

MedicinaIndex sampleIndex({List<Map<String, Object?>> items = sampleItems}) =>
    parseCatalog(catalogBytes(items));

class FakeMedicinaCatalogApi implements MedicinaCatalogApi {
  Future<CatalogResponse> Function(String? etag) onFetch = (_) async =>
      CatalogDownloaded(catalogBytes(sampleItems), etag: '"v1"');
  final etags = <String?>[];

  @override
  Future<CatalogResponse> fetch({String? etag}) {
    etags.add(etag);
    return onFetch(etag);
  }
}

class FakeBackupExclusion implements BackupExclusion {
  final excluded = <String>[];

  @override
  Future<void> exclude(String path) async {
    excluded.add(path);
    if (!File(path).existsSync()) throw StateError('excluded a missing file');
  }
}

class FakeMedicinaCatalog implements MedicinaCatalog {
  FakeMedicinaCatalog({this.storedIndex, CatalogRefresh? refreshResult})
    : refreshResult = refreshResult ?? const CatalogSkipped();

  MedicinaIndex? storedIndex;
  CatalogRefresh refreshResult;
  Completer<void>? gate;
  int storedCalls = 0;
  int refreshCalls = 0;

  @override
  Future<MedicinaIndex?> stored() async {
    storedCalls++;
    return storedIndex;
  }

  @override
  Future<CatalogRefresh> refresh() async {
    refreshCalls++;
    await gate?.future;
    return refreshResult;
  }
}

class FakeAvisador implements Avisador {
  bool permiso = true;
  bool exacta = true;
  bool concedeExacta = false;
  final programados = <Recordatorio>[];
  final cancelados = <Recordatorio>[];
  final unicos = <AvisoUnico>[];
  final unicosCancelados = <int>[];

  @override
  Future<bool> pedirPermiso() async => permiso;

  @override
  Future<bool> horaExacta() async => exacta;

  @override
  Future<bool> pedirHoraExacta() async => exacta = concedeExacta || exacta;

  @override
  Future<void> programar(Recordatorio recordatorio) async =>
      programados.add(recordatorio);

  @override
  Future<void> cancelar(Recordatorio recordatorio) async =>
      cancelados.add(recordatorio);

  @override
  Future<void> programarUnico(AvisoUnico aviso) async => unicos.add(aviso);

  @override
  Future<void> cancelarUnico(int id) async => unicosCancelados.add(id);
}

class MemoryRecordatoriosStore implements RecordatoriosStore {
  MemoryRecordatoriosStore([this.items = const []]);

  List<Recordatorio> items;

  @override
  Future<List<Recordatorio>> leer() async => items;

  @override
  Future<void> guardar(List<Recordatorio> recordatorios) async =>
      items = recordatorios;
}

class FakeLectorDeCaja implements LectorDeCaja {
  FakeLectorDeCaja([this.result = const LecturaCancelada()]);

  LecturaCaja result;
  int calls = 0;

  @override
  Future<LecturaCaja> leer() async {
    calls++;
    return result;
  }
}
