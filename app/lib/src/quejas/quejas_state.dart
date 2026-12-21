import 'package:equatable/equatable.dart';

import 'dias_habiles.dart';
import 'peticion.dart';
import 'queja_tema.dart';

enum QuejasStep { temas, como, tutela, preguntas, carta, radicar }

const quejasTitle = '¿Con quién es el problema?';
const radicarIntro = 'Envía la carta y guarda tu número de radicado.';
const tutelaIntro = 'Para cuando tu salud o tu vida están en riesgo';
const tutelaPasos = [
  'Ve a la Personería o a la Defensoría del Pueblo. Te ayudan gratis a escribirla.',
  'También puedes ir directo a cualquier juez. No necesitas abogado.',
  'Cuenta qué derecho te están negando y qué pides. Lleva tu cédula y las órdenes del médico.',
  'El juez debe decidir en máximo 10 días.',
];
const quejasTip = 'No necesitas abogado. Presentar una petición es gratis.';

class QuejasState extends Equatable {
  const QuejasState({
    required this.hoy,
    this.step = QuejasStep.temas,
    this.tema,
    this.nombre = '',
    this.documento = '',
    this.hechos = '',
    this.peticion = '',
    this.direccion = '',
    this.entidad = '',
    this.radicado = '',
    this.carta = '',
    this.radicacion,
  });

  final DateTime hoy;
  final QuejasStep step;
  final QuejaTema? tema;
  final String nombre;
  final String documento;
  final String hechos;
  final String direccion;
  final String entidad;
  final String radicado;
  final String peticion;
  final String carta;
  final DateTime? radicacion;

  bool get puedeArmar => hechos.trim().isNotEmpty && peticion.trim().isNotEmpty;

  List<String> get faltan => [
    if (nombre.trim().isEmpty) 'nombre',
    if (documento.trim().isEmpty) 'cédula',
    if (direccion.trim().isEmpty) 'correo para que te respondan',
  ];

  String? get faltaTexto {
    final items = faltan;
    if (items.isEmpty) return null;
    final lista = items.length == 1
        ? items.first
        : '${items.sublist(0, items.length - 1).join(', ')} y ${items.last}';
    return 'Falta: $lista';
  }

  String get datosResumen => [
    if (nombre.trim().isNotEmpty) nombre.trim(),
    if (documento.trim().isNotEmpty) 'C.C. ${documento.trim()}',
  ].join(' · ');

  String get destino =>
      entidad.trim().isEmpty ? tema!.destinatario : entidad.trim();

  String get vistaPrevia {
    final hechosLimpios = hechos.trim();
    return 'Señores $destino\nAsunto: Derecho de petición\n'
        '${hechosLimpios.isEmpty ? 'Escribe qué pasó y aquí verás tu carta.' : hechosLimpios}';
  }

  String get recordatorioTitulo =>
      'Te avisamos el ${fechaEnPalabras(plazo)} si no te han respondido';

  String get recordatorioDetalle =>
      'Son $diasParaResponder días hábiles desde el '
      '${fechaEnPalabras(fechaRadicacion, conDia: false)}. No cuentan '
      'sábados, domingos ni festivos.';

  DateTime get fechaRadicacion => radicacion ?? hoy;

  DateTime get plazo => sumarDiasHabiles(fechaRadicacion, diasParaResponder);

  /// The deadline sentence for the date the letter is filed.
  String get plazoTexto =>
      'Si la radicas el ${fechaEnPalabras(fechaRadicacion, conDia: false)}, '
      'te deben responder a más tardar el ${fechaEnPalabras(plazo)}.';

  /// How much of the deadline is left today, in words.
  String get restanteTexto => plazoRestante(
    hoy: hoy,
    plazo: plazo,
    vigilante: tema?.entidad ?? 'entidad que vigila',
  );

  String get comoTitulo => '${tema!.titulo}: así se hace';

  String get _aQuien => tema!.primero.startsWith('el ')
      ? 'al ${tema!.primero.substring(3)}'
      : 'a ${tema!.primero}';

  List<(String, String)> get pasosVista => [
    ('Escríbele primero $_aQuien', 'Te ayudamos a escribirla en 2 minutos.'),
    (
      'Espera la respuesta',
      'Tienen $diasParaResponder días hábiles para responder (Ley 1755 de 2015).',
    ),
    ('Si no responden, sube la queja', 'Ve a la ${tema!.entidad}.'),
  ];

  List<String> get pasos => [
    'Primero escríbele $_aQuien. Tiene $diasParaResponder días '
        'hábiles para responderte (Ley 1755 de 2015).',
    'Si no responde o no te gusta la respuesta, ve a la ${tema!.entidad}.',
    'Mirador te deja la carta lista. Tú la envías por el canal oficial y '
        'guardas el número de radicado.',
  ];

  /// What Escuchar reads for the screen as it is now.
  String get spoken => switch (step) {
    QuejasStep.temas =>
      'Quejas. $quejasTitle Escoge el tema: '
          '${QuejaTema.values.map((t) => t.titulo).join(', ')}.',
    QuejasStep.como => '$comoTitulo. ${pasos.join(' ')}',
    QuejasStep.tutela =>
      'Cómo pedir una tutela. $tutelaIntro ${tutelaPasos.join(' ')}',
    QuejasStep.radicar =>
      'Radícala. $radicarIntro $recordatorioTitulo. $recordatorioDetalle',
    QuejasStep.preguntas =>
      'Tu carta para ${tema!.primero}. '
          'Cuéntanos qué pasó y qué pides. Tu carta se escribe en tu celular.',
    QuejasStep.carta =>
      'Tu carta está lista. Puedes cambiarla. $plazoTexto $restanteTexto '
          'Este texto es un modelo, no asesoría jurídica.',
  };

  QuejasState copyWith({
    String? entidad,
    String? radicado,
    QuejasStep? step,
    QuejaTema? tema,
    String? nombre,
    String? documento,
    String? hechos,
    String? peticion,
    String? direccion,
    String? carta,
    DateTime? radicacion,
  }) => QuejasState(
    hoy: hoy,
    step: step ?? this.step,
    tema: tema ?? this.tema,
    nombre: nombre ?? this.nombre,
    documento: documento ?? this.documento,
    hechos: hechos ?? this.hechos,
    peticion: peticion ?? this.peticion,
    direccion: direccion ?? this.direccion,
    entidad: entidad ?? this.entidad,
    radicado: radicado ?? this.radicado,
    carta: carta ?? this.carta,
    radicacion: radicacion ?? this.radicacion,
  );

  @override
  List<Object?> get props => [
    hoy,
    step,
    tema,
    nombre,
    documento,
    hechos,
    peticion,
    direccion,
    entidad,
    radicado,
    carta,
    radicacion,
  ];
}
