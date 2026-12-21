import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/quejas_borrador.dart';

class MemoryMisQuejasStore implements MisQuejasStore {
  MemoryMisQuejasStore([this.quejas = const []]);

  List<QuejaEnviada> quejas;

  @override
  Future<List<QuejaEnviada>> leer() async => quejas;

  @override
  Future<void> guardar(List<QuejaEnviada> quejas) async => this.quejas = quejas;
}

class MemoryQuejasBorradores implements QuejasBorradores {
  Borrador? saved;

  @override
  Future<Borrador?> leer() async => saved;

  @override
  Future<void> guardar(Borrador borrador) async => saved = borrador;

  @override
  Future<void> borrar() async => saved = null;
}
