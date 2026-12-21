import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:mirador/src/hoy/dinero.dart';
import 'package:mirador/src/hoy/stored_catalog.dart';

/// The example `GET /v1/dinero` body from the task, as a JSON map.
Map<String, Object?> dineroJson({
  String? trmFecha,
  String? trmHasta,
  bool sinTrm = false,
  bool sinTasas = false,
}) {
  final json =
      jsonDecode(File('test/hoy/dinero.json').readAsStringSync())
          as Map<String, Object?>;
  if (trmFecha != null) {
    (json['trm']! as Map)['fecha'] = trmFecha;
    (json['trm']! as Map)['vigenteHasta'] = trmHasta ?? trmFecha;
  }
  if (sinTrm) json['trm'] = null;
  if (sinTasas) json['tasas'] = null;
  return json;
}

Uint8List dineroBytes(Object? json) =>
    Uint8List.fromList(utf8.encode(jsonEncode(json)));

Dinero dineroDeEjemplo({
  String? trmFecha,
  String? trmHasta,
  bool sinTrm = false,
  bool sinTasas = false,
}) => parseDineroJson(
  dineroJson(
    trmFecha: trmFecha,
    trmHasta: trmHasta,
    sinTrm: sinTrm,
    sinTasas: sinTasas,
  ),
);

class FakeDineroCatalog implements Catalog<Dinero> {
  FakeDineroCatalog({this.guardado, this.onRefresh});

  Dinero? guardado;
  Future<({CatalogRefresh status, Dinero? value})> Function()? onRefresh;
  int refreshes = 0;

  @override
  Future<Dinero?> stored() async => guardado;

  @override
  Future<({CatalogRefresh status, Dinero? value})> refresh() async {
    refreshes++;
    return onRefresh == null
        ? (status: CatalogRefresh.skipped, value: null)
        : await onRefresh!();
  }
}
