import '../mercado/mercado_copy.dart';
import 'obra.dart';
import 'plata.dart';

const obrasTitle = 'Obras públicas';

/// The most works the server returns for one search.
const obrasMaximo = 50;
const obrasIntro =
    'Mira en qué va una obra pública: cuánto vale, cuánto le han pagado y '
    'cuándo debe terminar. Los datos son del SECOP, donde el Estado publica '
    'sus contratos. Buscamos por el municipio de la entidad que contrata: en '
    'las ciudades grandes también salen obras de entidades nacionales.';
const obrasPrivacidad =
    'Las obras que sigues se guardan solo en tu celular. Para actualizarlas '
    'enviamos solo el número del contrato.';
const obrasBuscandoMessage = 'Buscando obras… un momento.';
const obrasCiudadCortaMessage = 'Escribe al menos 3 letras del municipio.';
const obrasPalabraCortaMessage =
    'La palabra debe tener al menos 3 letras, o déjala vacía.';
const obrasOfflineMessage =
    'Sin internet. Revisa tu conexión e intenta otra vez.';
const obrasFailureMessage =
    'No pudimos traer las obras ahora. Intenta en un rato.';
const obrasRefrescoFallidoMessage =
    'No pudimos actualizar tus obras. Te mostramos lo último que guardamos.';
const obrasPrompt = 'Escribe tu municipio para ver sus obras.';

String obrasVaciasMessage(String ciudad) =>
    'No encontramos obras en “$ciudad”. Revisa cómo se escribe el municipio.';

String obrasEncontradasMessage(int total) => switch (total) {
  1 => 'Encontramos 1 obra.',
  >= obrasMaximo =>
    'Te mostramos las $obrasMaximo más recientes. Escribe una palabra de la '
        'obra para encontrar la tuya.',
  _ => 'Encontramos $total obras, las más recientes primero.',
};

const obraSeguidaMessage =
    'Listo. Sigues esta obra y la verás arriba, en “Obras que sigues”.';

String obrasNovedadesMessage(int n) => n == 1
    ? '1 obra que sigues cambió desde la última vez.'
    : '$n obras que sigues cambiaron desde la última vez.';

const obraDejadaMessage = 'Ya no sigues esa obra.';

String? _fecha(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? null : fechaCorta(d);
}

/// Where the work is, such as `Ibagué, Tolima`.
String? obraLugar(Obra o) {
  final partes = [?o.ciudad, ?o.departamento];
  return partes.isEmpty ? null : partes.join(', ');
}

/// The money line, such as `Vale $42.299.433. Le han pagado el 25 %.`.
/// SECOP shows no payment for many finished works, so a zero is not read as
/// unpaid.
String? obraPlata(Obra o) {
  final valor = o.valor;
  if (valor == null) return null;
  return switch ((o.pagado, o.porcentajePagado)) {
    (0, _) => 'Vale ${pesos(valor)}. El SECOP todavía no muestra pagos.',
    (_, final int pagado) =>
      'Vale ${pesos(valor)}. Le han pagado el $pagado %.',
    _ => 'Vale ${pesos(valor)}.',
  };
}

/// The dates line, such as `Empezó el 26 jul. 2019. Termina el 15 oct. 2019.`.
String? obraFechas(Obra o) {
  final inicio = _fecha(o.inicio);
  final fin = _fecha(o.fin);
  final partes = [
    if (inicio != null) 'Empezó el $inicio.',
    if (fin != null) 'Termina el $fin.',
  ];
  return partes.isEmpty ? null : partes.join(' ');
}

/// Everything about [o], in the order the card shows it, for reading aloud.
String obraSpoken(Obra o) => [
  '${o.objeto}.',
  if (obraLugar(o) case final lugar?) '$lugar.',
  if (o.estado case final estado?) 'Estado: $estado.',
  ?obraPlata(o),
  ?obraFechas(o),
  if (o.contratista case final c?) 'Contratista: $c.',
  if (o.entidad case final e?) 'Contrata: $e.',
].join(' ');

const plataFalloMessage = 'No pudimos traer la plata del municipio ahora.';
const plataFuenteMessage =
    'Son datos del SECOP de las entidades del municipio, como la alcaldía y '
    'otras entidades territoriales. Pueden faltar contratos que no se '
    'publicaron.';
const plataGastoTitle = 'En qué se gasta';
const plataEntidadesTitle = 'Quién contrata';
const plataMayoresTitle = 'Los contratos más grandes';
const plataOtrasTitle = '¿Buscabas otro municipio?';

String plataTitle(Plata p) => 'La plata de ${p.ciudad} en ${p.anio}';

String _enteros(int n) => pesos(n).substring(1);

/// The headline, such as `Las entidades del municipio firmaron 9.413
/// contratos por $693.709.121.468.`.
String plataResumen(Plata p) =>
    'Las entidades del municipio firmaron '
    '${p.contratos == 1 ? '1 contrato' : '${_enteros(p.contratos)} contratos'}'
    ' por ${pesos(p.total)}.';

/// A group line, such as `Prestación de servicios · $1.000`.
String plataLinea(PlataGrupo g) => '${g.nombre} · ${pesos(g.total)}';

/// The one sentence Escuchar reads for [p].
String plataSpoken(Plata p) => '${plataTitle(p)}: ${plataResumen(p)}';

/// The lines of a large contract, in the order the card shows them.
List<String> plataContratoLineas(PlataContrato c) => [
  pesos(c.valor),
  if (c.contratista case final v?) 'Contratista: $v',
  if (c.entidad case final v?) 'Contrata: $v',
  if (_fecha(c.firma) case final v?) 'Firmado el $v.',
];

/// Where a shared work comes from.
const obraFuenteMessage = 'Datos públicos del SECOP II.';

/// A shared work that the SECOP no longer lists.
const obraNoEncontradaMessage =
    'No encontramos esa obra. Puede que ya no esté publicada.';
