import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/quejas/peticion.dart';
import 'package:mirador/src/quejas/queja_tema.dart';

void main() {
  group('routing', () {
    final expected = {
      QuejaTema.salud: (
        'Superintendencia Nacional de Salud',
        'https://www.supersalud.gov.co/es-co/atencion-ciudadano/pqrd',
      ),
      QuejaTema.banco: (
        'Superintendencia Financiera de Colombia',
        'https://www.superfinanciera.gov.co/formulesuqueja/faces/registro/registro.xhtml',
      ),
      QuejaTema.servicios: (
        'Superintendencia de Servicios Públicos Domiciliarios',
        'https://www.superservicios.gov.co',
      ),
      QuejaTema.telecom: (
        'Superintendencia de Industria y Comercio',
        'https://sedeelectronica.sic.gov.co/temas/proteccion-al-consumidor',
      ),
      QuejaTema.compra: (
        'Superintendencia de Industria y Comercio',
        'https://sedeelectronica.sic.gov.co/temas/proteccion-al-consumidor',
      ),
      QuejaTema.transporte: (
        'Superintendencia de Transporte',
        'https://sgdea.supertransporte.gov.co/ST.Correspondencia.Web/PQRSD/RadicadoMisional',
      ),
      QuejaTema.obra: (
        'Contraloría General de la República',
        'https://www.contraloria.gov.co',
      ),
      QuejaTema.funcionario: (
        'Procuraduría General de la Nación',
        'https://www.procuraduria.gov.co',
      ),
      QuejaTema.policia: (
        'Procuraduría General de la Nación',
        'https://www.procuraduria.gov.co',
      ),
    };

    for (final entry in expected.entries) {
      test('${entry.key.name} goes to ${entry.value.$1}', () {
        expect(entry.key.entidad, entry.value.$1);
        expect(entry.key.canal, Uri.parse(entry.value.$2));
      });
    }

    test('every theme has a title, a subtitle and a first recipient', () {
      expect(expected.keys.toSet(), QuejaTema.values.toSet());
      for (final tema in QuejaTema.values) {
        expect(tema.titulo, isNotEmpty);
        expect(tema.subtitulo, isNotEmpty);
        expect(tema.primero, isNotEmpty);
        expect(tema.destinatario, isNotEmpty);
      }
    });

    test('channels are https links', () {
      for (final tema in QuejaTema.values) {
        expect(tema.canal.scheme, 'https');
      }
    });
  });

  group('draft text', () {
    final draft = armarPeticion(
      tema: QuejaTema.salud,
      nombre: 'María Pérez',
      documento: '52.123.456',
      hechos: 'Me negaron la cita con el cardiólogo',
      peticion: 'Que me asignen la cita en menos de 15 días.',
      fecha: DateTime(2026, 11, 29),
    );

    test('carries the inputs and the legal basis', () {
      expect(draft, contains('María Pérez'));
      expect(draft, contains('52.123.456'));
      expect(draft, contains('Me negaron la cita con el cardiólogo.'));
      expect(draft, contains('Que me asignen la cita en menos de 15 días.'));
      expect(draft, contains('artículo 23 de la Constitución'));
      expect(draft, contains('Ley 1755 de 2015'));
      expect(draft, contains('15 días hábiles'));
      expect(draft, contains('29 de noviembre de 2026'));
      expect(draft, contains('Asunto: Derecho de petición'));
      expect(draft, contains('[Nombre de tu EPS]'));
    });

    test('blank name and document become placeholders', () {
      final blank = armarPeticion(
        tema: QuejaTema.banco,
        nombre: '  ',
        documento: '',
        hechos: 'Me cobraron una cuota que no autoricé.',
        peticion: 'Que me la devuelvan.',
        fecha: DateTime(2026, 11, 29),
      );
      expect(blank, contains('[Tu nombre]'));
      expect(blank, contains('[Tu cédula]'));
      expect(blank, contains('Que me la devuelvan.'));
    });
  });

  group('sharing', () {
    test('WhatsApp link carries the exact text', () {
      final uri = enlaceWhatsApp('Hola ñandú\nSegunda línea');
      expect(uri.scheme, 'whatsapp');
      expect(uri.host, 'send');
      expect(uri.queryParameters['text'], 'Hola ñandú\nSegunda línea');
    });

    test('mail link carries the subject and the text', () {
      final uri = enlaceCorreo('Texto & más');
      expect(uri.scheme, 'mailto');
      expect(uri.queryParameters['subject'], 'Derecho de petición');
      expect(uri.queryParameters['body'], 'Texto & más');
    });
  });
}
