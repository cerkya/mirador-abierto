import 'package:mirador/src/mercado/mercado_api.dart';
import 'package:mirador/src/mercado/precio_models.dart';
import 'package:mirador/src/mercado/precios_widget.dart';
import 'package:mirador/src/mercado/sipsa_api.dart';
import 'package:mirador/src/mercado/sipsa_models.dart';

class FakeMercadoApi implements MercadoApi {
  Future<Boletin?> Function() onBoletin = () async => null;
  int calls = 0;

  @override
  Future<Boletin?> boletin() {
    calls++;
    return onBoletin();
  }
}

const tomate = Precio(
  producto: 'TOMATE MILANO',
  presentacion: 'KILO',
  cantidad: 1,
  precioExtra: 4500,
  precioPrimera: 4000,
  libraExtra: 2250,
  libraPrimera: 2000,
  variacion: Variacion.baja,
);

const papa = Precio(
  producto: 'PAPA PASTUSA',
  presentacion: 'BULTO',
  cantidad: 50,
  precioExtra: 90000,
  precioPrimera: 90000,
  libraExtra: 900,
  libraPrimera: 900,
  variacion: Variacion.sube,
);

const huevo = Precio(
  producto: 'HUEVO ROJO AA',
  presentacion: '30 UNIDADES',
  cantidad: 1,
  precioExtra: 15000,
  precioPrimera: 15000,
  libraExtra: null,
  libraPrimera: null,
  variacion: Variacion.estable,
);

Boletin boletinDel(String fecha) =>
    Boletin(fecha: DateTime.parse(fecha), items: const [tomate, papa, huevo]);

class FakePreciosWidget implements PreciosWidget {
  final mostrados = <Boletin>[];
  Object? falla;

  @override
  Future<void> mostrar(Boletin boletin) async {
    mostrados.add(boletin);
    if (falla case final error?) throw error;
  }
}

class FakeSipsaApi implements SipsaApi {
  Future<List<MercadoSipsa>> Function() onMercados = () async => const [];
  Future<PreciosSipsa?> Function(String municipio) onPrecios = (_) async =>
      null;
  List<MercadoSipsa>? mercadosGuardadosValue;
  final preciosGuardadosValue = <String, PreciosSipsa>{};
  int mercadosCalls = 0;
  final pedidos = <String>[];

  @override
  Future<List<MercadoSipsa>> mercados() {
    mercadosCalls++;
    return onMercados();
  }

  @override
  Future<PreciosSipsa?> precios(String municipio) {
    pedidos.add(municipio);
    return onPrecios(municipio);
  }

  @override
  List<MercadoSipsa>? mercadosGuardados() => mercadosGuardadosValue;

  @override
  PreciosSipsa? preciosGuardados(String municipio) =>
      preciosGuardadosValue[municipio];
}

MercadoSipsa mercadoSipsa(String municipioId, String fuente) => MercadoSipsa(
  municipioId: municipioId,
  fuente: fuente,
  fecha: DateTime(2026, 12, 7),
);

final mercadosSipsa = [
  mercadoSipsa('05001', 'Medellín, Central Mayorista de Antioquia'),
  mercadoSipsa('15001', 'Tunja, Complejo de Servicios del Sur'),
  mercadoSipsa('11001', 'Bogotá, D.C., Corabastos'),
  mercadoSipsa('76001', 'Cali, Cavasa'),
  mercadoSipsa('76001', 'Cali, Santa Elena'),
];

const cebolla = ProductoSipsa(
  articulo: 'Cebolla junca',
  grupo: 'VERDURAS Y HORTALIZAS',
  minimoKg: 1200,
  maximoKg: 1500,
  promedioKg: 1350,
);

const arracacha = ProductoSipsa(
  articulo: 'Arracacha',
  grupo: 'TUBERCULOS, RAICES Y PLATANOS',
  minimoKg: null,
  maximoKg: null,
  promedioKg: 2100,
);

PreciosSipsa preciosSipsa(String municipioId, List<String> fuentes) =>
    PreciosSipsa(
      municipioId: municipioId,
      mercados: [
        for (final (i, fuente) in fuentes.indexed)
          PlazaSipsa(
            fuenteId: 50 + i,
            fuente: fuente,
            fecha: DateTime(2026, 12, 7),
            items: const [cebolla, arracacha],
          ),
      ],
    );
