import 'dias_habiles.dart';
import 'queja_tema.dart';

/// Business days the entity has to answer a general petition (Ley 1755 de
/// 2015, art. 14).
const diasParaResponder = 15;

/// How much of a petition's deadline is left on [hoy], in words. Once it is
/// over, points to [vigilante], the entity that oversees the company.
String plazoRestante({
  required DateTime hoy,
  required DateTime plazo,
  required String vigilante,
}) {
  final hoyDia = DateTime(hoy.year, hoy.month, hoy.day);
  if (plazo.isBefore(hoyDia)) {
    return 'El plazo ya se venció. Si no te respondieron, ve a la $vigilante.';
  }
  if (plazo == hoyDia) return 'Hoy se vence el plazo.';
  final dias = diasHabilesEntre(hoy, plazo);
  return dias == 1 ? 'Queda 1 día hábil.' : 'Quedan $dias días hábiles.';
}

/// The disclaimer shown with every draft.
const peticionAviso =
    'Es un texto modelo, no asesoría jurídica. Mirador te ayuda a escribir el '
    'borrador. No es un abogado ni te representa, y no garantiza la respuesta. '
    'Revisa los datos antes de firmar.';

String _cierre(String texto) {
  final limpio = texto.trim();
  return RegExp(r'[.!?]$').hasMatch(limpio) ? limpio : '$limpio.';
}

String _o(String texto, String marcador) {
  final limpio = texto.trim();
  return limpio.isEmpty ? marcador : limpio;
}

/// Builds the derecho de petición text on the device from the person's
/// answers. Blank name or document stay as bracketed placeholders.
String armarPeticion({
  required QuejaTema tema,
  required String nombre,
  required String documento,
  required String hechos,
  required String peticion,
  required DateTime fecha,
  String direccion = '',
  String entidad = '',
}) {
  final quien = _o(nombre, '[Tu nombre]');
  final cedula = _o(documento, '[Tu cédula]');
  return '${fechaEnPalabras(fecha, conDia: false)}\n\n'
      'Señores\n${_o(entidad, tema.destinatario)}\n\n'
      'Asunto: Derecho de petición\n\n'
      'Yo, $quien, identificado(a) con cédula de ciudadanía $cedula, '
      'ejerzo el derecho de petición y me dirijo a ustedes con respeto.\n\n'
      'Hechos:\n${_cierre(hechos)}\n\n'
      'Petición:\n${_cierre(peticion)}\n\n'
      'Fundamento legal: artículo 23 de la Constitución Política y Ley 1755 '
      'de 2015. Tienen $diasParaResponder días hábiles para responder '
      '(artículo 14 de la Ley 1755 de 2015).\n\n'
      'Recibo la respuesta en: ${_o(direccion, '[Tu dirección o correo electrónico]')}\n\n'
      'Atentamente,\n$quien\nC.C. $cedula';
}

/// A link that opens WhatsApp with [texto] ready to send. It is not a web
/// address, so a phone without WhatsApp never sends the text to a browser.
Uri enlaceWhatsApp(String texto) =>
    Uri.parse('whatsapp://send?text=${Uri.encodeComponent(texto)}');

/// Shown when the phone has no WhatsApp to open the letter in.
const sinWhatsApp =
    'No encontramos WhatsApp en este teléfono. Prueba con «Enviar por '
    'correo» o «Copiar la carta».';

/// A mail link with [texto] as the body and no recipient.
Uri enlaceCorreo(String texto) => Uri.parse(
  'mailto:?subject=${Uri.encodeComponent('Derecho de petición')}'
  '&body=${Uri.encodeComponent(texto)}',
);
