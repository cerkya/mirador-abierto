import '../mercado/mercado_copy.dart';
import 'clinica.dart';

const clinicasTitle = '¿Está habilitada esta clínica?';
const clinicasIntro =
    'Revisa si una clínica, hospital, laboratorio o consultorio está '
    'inscrito en el REPS, el registro del Ministerio de Salud de quienes '
    'pueden atender pacientes.';
const clinicasPrivacidad =
    'Lo que buscas no se guarda en tu celular. Solo enviamos el nombre o el '
    'NIT y el municipio del campo, si lo dejas.';
const clinicasPrompt =
    'Escribe el nombre o el NIT de la clínica para revisarla.';
const clinicasBuscandoMessage = 'Buscando en el REPS… un momento.';
const clinicasNombreCortoMessage = 'Escribe al menos 3 letras del nombre.';
const clinicasNumeroMessage =
    'Escribe el NIT completo, con 9 o 10 números, o el nombre.';
const clinicasMunicipioCortoMessage =
    'El municipio debe tener al menos 3 letras, o déjalo vacío.';
const clinicasOfflineMessage =
    'Sin internet. Revisa tu conexión e intenta otra vez.';
const clinicasFailureMessage =
    'No pudimos consultar el REPS ahora. Intenta en un rato.';

const clinicaHabilitadaTitle = 'Habilitada en el REPS';
const clinicaConfirmaMessage =
    'Revisa que el nombre, el municipio y la dirección sean los de tu '
    'clínica: un nombre parecido puede ser otro lugar.';
const clinicaNoEncontradaTitle = 'No la encontramos en el REPS';
const clinicaServiciosMessage =
    'El Ministerio no publica en datos abiertos qué servicios tiene '
    'habilitados cada sede (por ejemplo urgencias o laboratorio). Míralos en '
    'el REPS con el código de la sede.';

/// The most sites the server returns for one search.
const clinicasMaximo = 20;

String? _corte(String? fecha) {
  final d = fecha == null ? null : DateTime.tryParse(fecha);
  return d == null ? null : fechaCorta(d);
}

/// The line that says how fresh the REPS data is.
String? clinicasCorteMessage(String? fechaCorte) =>
    switch (_corte(fechaCorte)) {
      final f? => 'Datos del REPS con corte al $f.',
      null => null,
    };

String clinicaNoEncontradaMessage(String consulta, String? fechaCorte) {
  final corte = _corte(fechaCorte);
  return 'No encontramos “$consulta” en el REPS'
      '${corte == null ? '' : ' con corte al $corte'}. Eso no siempre quiere '
      'decir que no esté habilitada: prueba con el NIT o con menos palabras, '
      'y si sigue sin aparecer, búscala en el REPS antes de confiar.';
}

String clinicasEncontradasMessage(int total) => switch (total) {
  1 => 'Encontramos 1 sede inscrita.',
  >= clinicasMaximo =>
    'Te mostramos $clinicasMaximo sedes. Escribe más palabras o el municipio '
        'para encontrar la tuya.',
  _ => 'Encontramos $total sedes inscritas.',
};

/// The kind of provider in plain words.
String? clinicaTipo(Clinica c) => switch (c.clase) {
  null => null,
  'Instituciones Prestadoras de Servicios de Salud - IPS' =>
    'Clínica, hospital o centro de salud (IPS)',
  'Profesional Independiente' => 'Profesional de la salud independiente',
  'Transporte Especial de Pacientes' => 'Transporte de pacientes',
  'Objeto Social Diferente a la Prestación de Servicios de Salud' =>
    'Empresa que también presta servicios de salud',
  final otra => otra,
};

/// Whether the provider is public or private, in plain words.
String? clinicaNaturaleza(Clinica c) {
  final n = c.naturaleza;
  if (n == null) return null;
  return c.ese ? '$n, Empresa Social del Estado (ESE)' : n;
}

/// Where the site is, such as `LETICIA, Amazonas`.
String? clinicaLugar(Clinica c) {
  final partes = [?c.municipio, ?c.departamento];
  return partes.isEmpty ? null : partes.join(', ');
}

/// Every line of a site card, in the order shown.
List<String> clinicaLineas(Clinica c) => [
  if (c.sede case final s?) 'Sede: $s',
  if (clinicaTipo(c) case final t?) 'Tipo: $t',
  ?clinicaNaturaleza(c),
  if (c.direccion case final d?) 'Dirección: $d',
  ?clinicaLugar(c),
  if (c.nit case final n?) 'NIT: $n',
  'Código en el REPS: ${c.id}',
];

/// What Escuchar reads for one site.
String clinicaSpoken(Clinica c) => [
  '${c.prestador}.',
  if (c.sede case final s?) 'Sede $s.',
  if (clinicaLugar(c) case final l?) 'En $l.',
  if (clinicaTipo(c) case final t?) '$t.',
].join(' ');

Uri? clinicaComoLlegarUri(Clinica c) {
  final query = switch ((c.latitud, c.longitud, c.direccion)) {
    (final double lat, final double lng, _) => '$lat,$lng',
    (_, _, final String direccion) => [
      direccion,
      ?c.municipio,
      ?c.departamento,
    ].join(', '),
    _ => null,
  };
  if (query == null) return null;
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': query,
  });
}

Uri? clinicaLlamarUri(Clinica c) {
  final numero = c.telefono?.replaceAll(RegExp(r'[^0-9+]'), '');
  if (numero == null || numero.isEmpty) return null;
  return Uri(scheme: 'tel', path: numero);
}
