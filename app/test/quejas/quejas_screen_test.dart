import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/recordatorios.dart';
import 'package:mirador/src/quejas/dias_habiles_strip.dart';
import 'package:mirador/src/quejas/mis_quejas.dart';
import 'package:mirador/src/quejas/mis_quejas_cubit.dart';
import 'package:mirador/src/quejas/mis_quejas_widgets.dart';
import 'package:mirador/src/quejas/queja_tema.dart';
import 'package:mirador/src/quejas/quejas_borrador.dart';
import 'package:mirador/src/settings/settings_cubit.dart';
import 'package:mirador/src/settings/settings_store.dart';
import 'package:mirador/src/ui/mirador_header.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../compartir/fakes.dart';
import '../medicinas/fixtures.dart';
import '../shell/fakes.dart';
import '../support/mirador_test_app.dart';
import '../support/open_quejas.dart';
import 'mis_quejas_fakes.dart';

class _NoNetwork extends HttpOverrides {
  int attempts = 0;

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    attempts++;
    throw StateError('The Quejas flow must not use the network.');
  }
}

void main() {
  late FakeSpeaker speaker;
  late RecordingCardSharer sharer;
  late List<Uri> opened;
  late List<String> copied;
  late SharedPreferences prefs;
  late MemoryQuejasBorradores borradores;
  var whatsAppOpens = true;

  Future<void> loadFont(WidgetTester tester) => tester.runAsync(() async {
    final loader = FontLoader('Geist');
    for (final weight in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
      final bytes = File('assets/fonts/Geist-$weight.ttf').readAsBytesSync();
      loader.addFont(Future.value(ByteData.sublistView(bytes)));
    }
    await loader.load();
  });

  Future<void> pumpQuejas(
    WidgetTester tester, {
    Map<String, Object> saved = const {},
    Borrador? draft,
    MisQuejasStore? enviadas,
    DateTime? now,
    Avisador? avisador,
  }) async {
    await loadFont(tester);
    SharedPreferences.setMockInitialValues({...saved});
    prefs = await SharedPreferences.getInstance();
    final settings = SettingsCubit(SettingsStore(prefs));
    await settings.load();
    borradores = MemoryQuejasBorradores()..saved = draft;
    whatsAppOpens = true;
    sharer = RecordingCardSharer();
    speaker = FakeSpeaker();
    opened = [];
    copied = [];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    tester.view.physicalSize = const Size(800, 3200);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      miradorTestApp(
        settings: settings,
        speaker: speaker,
        features: fakeFeatures(
          now: () => now ?? DateTime(2026, 11, 27, 10),
          enviadas: enviadas,
          borradores: borradores,
          avisador: avisador,
        ),
        cardSharer: sharer,
        openUrl: (url) async {
          opened.add(url);
          return url.scheme != 'whatsapp' || whatsAppOpens;
        },
      ),
    );
    await tester.pumpAndSettle();
    await openQuejas(tester);
  }

  Future<void> tapText(WidgetTester tester, String label) async {
    await tester.pump();
    if (find.text(label).evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        find.text(label),
        200,
        scrollable: find
            .descendant(
              of: find.byKey(const ValueKey('screen-quejas')),
              matching: find.byType(Scrollable),
            )
            .first,
      );
    }
    final target = find.text(label).first;
    await tester.ensureVisible(target);
    await tester.pump();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> elegirTema(WidgetTester tester, String tema) async {
    await tapText(tester, 'Escribir una queja nueva');
    await tester.tap(
      find.descendant(of: find.byType(BottomSheet), matching: find.text(tema)),
    );
    await tester.pumpAndSettle();
  }

  Finder campo(String label) => find.descendant(
    of: find.widgetWithText(CkInput, label),
    matching: find.byType(TextField),
  );

  Future<void> escribir(WidgetTester tester, String label, String text) async {
    final field = campo(label);
    await tester.ensureVisible(field);
    await tester.pump();
    await tester.enterText(field, text);
    await tester.pump();
  }

  Future<void> reachForm(WidgetTester tester) async {
    await elegirTema(tester, 'EPS o salud');
    await tapText(tester, 'Escribir mi carta');
  }

  Future<void> fillStory(WidgetTester tester) async {
    await escribir(
      tester,
      '¿Qué pasó?',
      'Me negaron la cita con el cardiólogo',
    );
    await escribir(tester, '¿Qué pides?', 'Que me asignen la cita');
  }

  Future<void> fillDatos(WidgetTester tester) async {
    await tapText(tester, 'Tus datos');
    await escribir(tester, 'Tu nombre completo', 'María Pérez');
    await escribir(tester, 'Tu cédula', '52.123.456');
    await escribir(tester, 'Tu correo o dirección', 'maria@correo.co');
  }

  Future<void> fillForm(WidgetTester tester) async {
    await tapText(tester, 'Sanitas EPS');
    await fillStory(tester);
    await fillDatos(tester);
  }

  Future<void> reachLetter(WidgetTester tester) async {
    await reachForm(tester);
    await fillForm(tester);
    await tapText(tester, 'Ver la carta completa');
  }

  Future<void> reachRadicar(WidgetTester tester) async {
    await reachForm(tester);
    await fillForm(tester);
    await tapText(tester, 'Seguir: radicar la carta');
  }

  Future<void> listen(WidgetTester tester) async {
    await tester.tap(find.bySemanticsLabel('Escuchar esta pantalla'));
    await tester.pumpAndSettle();
  }

  testWidgets('the router is one place with one title and a new-queja button', (
    tester,
  ) async {
    await pumpQuejas(tester);
    expect(find.byKey(const ValueKey('screen-quejas')), findsOneWidget);
    expect(find.byType(MiradorHeader), findsOneWidget);
    expect(find.text('Escribir una queja nueva'), findsOneWidget);
    expect(find.text(quejasVaciasTexto), findsOneWidget);
    expect(
      find.text('No necesitas abogado. Presentar una petición es gratis.'),
      findsOneWidget,
    );
    expect(find.text('EPS o salud'), findsNothing);
  });

  testWidgets('the new-queja button lists the themes and opens the flow', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await tapText(tester, 'Escribir una queja nueva');
    expect(find.text('¿Con quién es el problema?'), findsOneWidget);
    for (final title in [
      'EPS o salud',
      'Banco, crédito o seguro',
      'Luz, agua o gas',
      'Internet, celular o televisión',
      'Una compra o garantía',
      'Transporte',
      'Una obra o un contrato público',
      'Un funcionario público',
      'La Policía',
    ]) {
      expect(find.text(title), findsOneWidget, reason: title);
    }
    await tester.tap(find.text('EPS o salud'));
    await tester.pumpAndSettle();
    expect(find.text('Escríbele primero a tu EPS'), findsOneWidget);
    expect(
      tester.widget<MiradorHeader>(find.byType(MiradorHeader)).title,
      'Revisar',
    );
    expect(find.byKey(const ValueKey('revisar-modos')), findsOneWidget);
    expect(find.text('EPS o salud'), findsWidgets);
  });

  testWidgets('a theme names who to write to and opens the official channel', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await elegirTema(tester, 'EPS o salud');
    expect(find.text('Citas, medicinas, autorizaciones'), findsOneWidget);
    expect(find.text('Escríbele primero a tu EPS'), findsOneWidget);
    expect(find.text('Espera la respuesta'), findsOneWidget);
    expect(find.text('Si no responden, sube la queja'), findsOneWidget);
    expect(find.textContaining('15 días hábiles'), findsOneWidget);
    expect(opened, isEmpty);
    await tapText(tester, 'Ir a la Superintendencia Nacional de Salud');
    expect(opened, [
      Uri.parse('https://www.supersalud.gov.co/es-co/atencion-ciudadano/pqrd'),
    ]);
  });

  testWidgets('a health topic shows how to ask for a tutela', (tester) async {
    await pumpQuejas(tester);
    await elegirTema(tester, 'EPS o salud');
    expect(
      find.textContaining('¿Es urgente para tu salud o tu vida?'),
      findsOneWidget,
    );
    final action = find.bySemanticsLabel('Cómo pedir una tutela');
    expect(action, findsOneWidget);
    expect(tester.getSize(action).height, greaterThanOrEqualTo(44));
    await tapText(tester, 'Cómo pedir una tutela');
    expect(
      find.text('Para cuando tu salud o tu vida están en riesgo'),
      findsOneWidget,
    );
    expect(
      find.textContaining('Ve a la Personería o a la Defensoría del Pueblo'),
      findsOneWidget,
    );
    expect(
      find.text('El juez debe decidir en máximo 10 días.'),
      findsOneWidget,
    );
    await tapText(tester, 'EPS o salud');
    expect(find.text('Escríbele primero a tu EPS'), findsOneWidget);
  });

  testWidgets('a topic that is not health has no tutela card', (tester) async {
    await pumpQuejas(tester);
    await elegirTema(tester, 'Banco, crédito o seguro');
    expect(find.text('Cómo pedir una tutela'), findsNothing);
    expect(
      find.text(
        'Escríbele primero al banco o su defensor del consumidor financiero',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the form needs what happened and what is asked', (tester) async {
    await pumpQuejas(tester);
    await elegirTema(tester, 'Banco, crédito o seguro');
    await tapText(tester, 'Escribir mi carta');
    CkButton primary() => tester.widget<CkButton>(
      find.widgetWithText(CkButton, 'Seguir: radicar la carta'),
    );
    CkButton full() => tester.widget<CkButton>(
      find.widgetWithText(CkButton, 'Ver la carta completa'),
    );
    expect(primary().onPressed, isNull);
    expect(full().onPressed, isNull);
    await escribir(tester, '¿Qué pasó?', 'Me cobraron algo');
    expect(primary().onPressed, isNull);
    await escribir(tester, '¿Qué pides?', 'Que me lo devuelvan');
    expect(primary().onPressed, isNotNull);
    expect(full().onPressed, isNotNull);
  });

  testWidgets('the entity question names the topic and fills the letter', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachForm(tester);
    expect(find.text('¿A qué EPS le escribes?'), findsOneWidget);
    await escribir(tester, '¿A qué EPS le escribes?', 'Nueva EPS');
    await fillStory(tester);
    await tapText(tester, 'Ver la carta completa');
    final letter = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    expect(letter, contains('Señores\nNueva EPS'));
    expect(letter, isNot(contains('[Nombre de tu EPS]')));
  });

  testWidgets('Tus datos says what is missing until it is complete', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachForm(tester);
    expect(
      find.text('Falta: nombre, cédula y correo para que te respondan'),
      findsOneWidget,
    );
    await tapText(tester, 'Tus datos');
    await escribir(tester, 'Tu nombre completo', 'Ana Gómez');
    expect(
      find.text('Falta: cédula y correo para que te respondan'),
      findsOneWidget,
    );
    await escribir(tester, 'Tu cédula', '52.123.456');
    expect(find.text('Falta: correo para que te respondan'), findsOneWidget);
    expect(find.text('Ana Gómez · C.C. 52.123.456'), findsOneWidget);
    await escribir(tester, 'Tu correo o dirección', 'ana@correo.co');
    expect(find.textContaining('Falta:'), findsNothing);
  });

  testWidgets('the letter preview shows the story and opens the full letter', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachForm(tester);
    await fillStory(tester);
    expect(find.text('Así va tu carta'), findsOneWidget);
    expect(
      find.textContaining('Me negaron la cita con el cardiólogo'),
      findsWidgets,
    );
    await tapText(tester, 'Ver la carta completa');
    expect(find.text('Tu carta está lista'), findsOneWidget);
  });

  testWidgets(
    'Radícala counts 15 business days and skips the 8 December holiday',
    (tester) async {
      await pumpQuejas(tester, now: DateTime(2026, 12, 1, 10));
      await reachForm(tester);
      await fillStory(tester);
      await tapText(tester, 'Seguir: radicar la carta');
      expect(find.text('Radícala'), findsOneWidget);
      expect(find.text('Paso 3 de 3'), findsOneWidget);
      for (final via in ['Por correo', 'Por su página web', 'En persona']) {
        expect(find.text(via), findsOneWidget, reason: via);
      }
      expect(
        find.text(
          'Te avisamos el miércoles 23 de diciembre de 2026 si no te han '
          'respondido',
        ),
        findsOneWidget,
      );
      expect(
        find.text(
          'Son 15 días hábiles desde el 1 de diciembre de 2026. No cuentan '
          'sábados, domingos ni festivos.',
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Radícala sends the letter by email and copies it for the web form',
    (tester) async {
      await pumpQuejas(tester);
      await reachRadicar(tester);
      await tapText(tester, 'Por correo');
      expect(opened.single.scheme, 'mailto');
      expect(opened.single.queryParameters['body'], contains('María Pérez'));
      await tapText(tester, 'Por su página web');
      expect(copied.single, contains('María Pérez'));
      expect(find.text('Copiamos la carta.'), findsOneWidget);
    },
  );

  testWidgets('Radícala keeps the number and the date in Mis quejas', (
    tester,
  ) async {
    final enviadas = MemoryMisQuejasStore();
    await pumpQuejas(
      tester,
      enviadas: enviadas,
      now: DateTime(2026, 12, 1, 10),
    );
    await reachRadicar(tester);
    await escribir(tester, 'Número de radicado', '2026-123456');
    await tapText(tester, 'Guardar y activar recordatorio');
    expect(enviadas.quejas, [
      QuejaEnviada(
        id: 1,
        tema: QuejaTema.salud,
        radicacion: DateTime(2026, 12, 1),
        entidad: 'Sanitas EPS',
        radicado: '2026-123456',
      ),
    ]);
    final guardado = jsonEncode(enviadas.quejas.first.toJson());
    for (final privado in ['María', '52.123.456', 'maria@correo.co', 'cita']) {
      expect(guardado, isNot(contains(privado)));
    }
    expect(find.text('Sanitas EPS · EPS o salud'), findsOneWidget);
    expect(find.text('Radicado: 2026-123456'), findsOneWidget);
    expect(find.text('15 días hábiles', findRichText: true), findsOneWidget);
    expect(find.text(quejaGuardadaMessage), findsOneWidget);
    expect(borradores.saved, isNull);
  });

  testWidgets('saving schedules one reminder at 9 a. m. on the deadline', (
    tester,
  ) async {
    final avisador = FakeAvisador();
    await pumpQuejas(
      tester,
      avisador: avisador,
      now: DateTime(2026, 12, 1, 10),
    );
    await reachRadicar(tester);
    await tapText(tester, 'Guardar y activar recordatorio');
    final aviso = avisador.unicos.single;
    expect(aviso.cuando, DateTime(2026, 12, 23, 9));
    expect(aviso.id, quejaAvisoId(1));
    expect(aviso.cuerpo, isNot(contains('María')));
  });

  testWidgets('without notification permission the queja is still saved', (
    tester,
  ) async {
    final avisador = FakeAvisador()..permiso = false;
    final enviadas = MemoryMisQuejasStore();
    await pumpQuejas(tester, avisador: avisador, enviadas: enviadas);
    await reachRadicar(tester);
    await tapText(tester, 'Guardar y activar recordatorio');
    expect(enviadas.quejas, hasLength(1));
    expect(avisador.unicos, isEmpty);
    expect(find.textContaining('permiso de notificaciones'), findsOneWidget);
  });

  testWidgets(
    'the filing date comes from the date picker and moves the reminder',
    (tester) async {
      final enviadas = MemoryMisQuejasStore();
      await pumpQuejas(tester, enviadas: enviadas);
      await reachRadicar(tester);
      expect(find.text('27 de noviembre de 2026'), findsOneWidget);
      await tapText(tester, '27 de noviembre de 2026');
      await tester.tap(find.text('10'));
      await tester.tap(find.widgetWithText(TextButton, 'ACEPTAR'));
      await tester.pumpAndSettle();
      expect(find.text('10 de noviembre de 2026'), findsOneWidget);
      expect(
        find.text(
          'Te avisamos el miércoles 2 de diciembre de 2026 si no te han '
          'respondido',
        ),
        findsOneWidget,
      );
      await tapText(tester, 'Guardar y activar recordatorio');
      expect(enviadas.quejas.single.radicacion, DateTime(2026, 11, 10));
    },
  );

  testWidgets('the letter holds the inputs, the deadline and the disclaimer', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    final letter = tester
        .widget<TextField>(find.byType(TextField))
        .controller!
        .text;
    expect(letter, contains('Sanitas EPS'));
    expect(letter, contains('María Pérez'));
    expect(letter, contains('52.123.456'));
    expect(letter, contains('Me negaron la cita con el cardiólogo.'));
    expect(letter, contains('Que me asignen la cita.'));
    expect(letter, contains('Ley 1755 de 2015'));
    expect(letter, contains('27 de noviembre de 2026'));
    expect(
      find.textContaining(
        'te deben responder a más tardar el lunes 21 de diciembre de 2026',
      ),
      findsOneWidget,
    );
    expect(
      find.textContaining('Es un texto modelo, no asesoría jurídica.'),
      findsOneWidget,
    );
    expect(
      find.textContaining('No es un abogado ni te representa'),
      findsOneWidget,
    );
    expect(
      find.textContaining('La carta se arma en tu celular.'),
      findsOneWidget,
    );
  });

  testWidgets('the deadline shares as a picture without the person\'s data', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    await tapText(tester, 'Compartir el plazo');
    final (_, text) = await shareFromSheet(tester, sharer);
    expect(text, contains('Plazo de mi petición'));
    expect(text, contains('te deben responder a más tardar el'));
    expect(text, contains('Ley 1755 de 2015'));
    expect(text, isNot(contains('María')));
    expect(text, isNot(contains('52.123.456')));
    expect(text, isNot(contains('cardiólogo')));
  });

  testWidgets('the filing date can change and the deadline follows', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    await tapText(tester, 'Cambiar la fecha');
    await tester.tap(find.text('10'));
    await tester.tap(find.widgetWithText(TextButton, 'ACEPTAR'));
    await tester.pumpAndSettle();
    expect(find.textContaining('el 10 de noviembre de 2026'), findsOneWidget);
    expect(
      find.textContaining('miércoles 2 de diciembre de 2026'),
      findsOneWidget,
    );
  });

  testWidgets('WhatsApp shares the edited letter and Copiar copies it', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    final edited = 'Carta que cambié yo.\nSegunda línea.';
    await tester.enterText(find.byType(TextField), edited);
    await tester.pump();
    expect(opened, isEmpty);
    await tapText(tester, 'Enviar por WhatsApp');
    expect(opened.single.scheme, 'whatsapp');
    expect(opened.single.host, 'send');
    expect(opened.single.queryParameters['text'], edited);
    await tapText(tester, 'Copiar la carta');
    expect(copied, [edited]);
    await tapText(tester, 'Enviar por correo');
    expect(opened.last.scheme, 'mailto');
    expect(opened.last.queryParameters['body'], edited);
  });

  testWidgets('without WhatsApp the person is told and no web link opens', (
    tester,
  ) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    whatsAppOpens = false;
    await tapText(tester, 'Enviar por WhatsApp');
    expect(opened.map((u) => u.scheme), ['whatsapp']);
    expect(opened.where((u) => u.scheme.startsWith('http')), isEmpty);
    expect(
      find.text(
        'No encontramos WhatsApp en este teléfono. Prueba con «Enviar por '
        'correo» o «Copiar la carta».',
      ),
      findsOneWidget,
    );
  });

  testWidgets('the entity channel opens from the letter', (tester) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    await tapText(tester, 'Ir a la página oficial');
    expect(opened.single.host, 'www.supersalud.gov.co');
  });

  testWidgets('Borrar empties the letter and the form', (tester) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    await tapText(tester, 'Borrar mi carta');
    expect(find.text('Escribir una queja nueva'), findsOneWidget);
    await reachForm(tester);
    for (final label in [
      '¿A qué EPS le escribes?',
      '¿Qué pasó?',
      '¿Qué pides?',
    ]) {
      expect(
        tester.widget<TextField>(campo(label)).controller!.text,
        isEmpty,
        reason: label,
      );
    }
    await tapText(tester, 'Tus datos');
    for (final label in [
      'Tu nombre completo',
      'Tu cédula',
      'Tu correo o dirección',
    ]) {
      expect(
        tester.widget<TextField>(campo(label)).controller!.text,
        isEmpty,
        reason: label,
      );
    }
  });

  testWidgets('going back from the letter keeps the answers', (tester) async {
    await pumpQuejas(tester);
    await reachLetter(tester);
    await tapText(tester, 'Tu carta');
    expect(
      tester.widget<TextField>(campo('¿Qué pasó?')).controller!.text,
      'Me negaron la cita con el cardiólogo',
    );
    await tapText(tester, 'Tus datos');
    expect(
      tester.widget<TextField>(campo('Tu nombre completo')).controller!.text,
      'María Pérez',
    );
  });

  testWidgets('the screen survives a tab switch', (tester) async {
    await pumpQuejas(tester);
    await elegirTema(tester, 'EPS o salud');
    await tester.tap(find.byKey(const ValueKey('tab-Hoy')));
    await tester.pumpAndSettle();
    await openQuejas(tester);
    expect(find.text('Escríbele primero a tu EPS'), findsOneWidget);
  });

  group('Escuchar', () {
    testWidgets('reads the router', (tester) async {
      await pumpQuejas(tester);
      await listen(tester);
      expect(
        speaker.spoken.last,
        startsWith('Quejas. ¿Con quién es el problema?'),
      );
      expect(speaker.spoken.last, contains('EPS o salud'));
    });

    testWidgets('reads the steps of a theme', (tester) async {
      await pumpQuejas(tester);
      await elegirTema(tester, 'EPS o salud');
      await listen(tester);
      expect(speaker.spoken.last, contains('Primero escríbele a tu EPS.'));
      expect(
        speaker.spoken.last,
        contains('Superintendencia Nacional de Salud'),
      );
    });

    testWidgets('reads the reminder date on the filing step', (tester) async {
      await pumpQuejas(tester, now: DateTime(2026, 12, 1, 10));
      await reachRadicar(tester);
      await listen(tester);
      final said = speaker.spoken.last;
      expect(said, contains('Radícala'));
      expect(said, contains('miércoles 23 de diciembre de 2026'));
      expect(said, isNot(contains('María')));
      expect(said, isNot(contains('52.123.456')));
    });

    testWidgets('reads the deadline but not the person\'s data', (
      tester,
    ) async {
      await pumpQuejas(tester);
      await reachLetter(tester);
      await listen(tester);
      final said = speaker.spoken.last;
      expect(said, contains('lunes 21 de diciembre de 2026'));
      expect(said, contains('modelo, no asesoría jurídica'));
      expect(said, isNot(contains('María')));
      expect(said, isNot(contains('52.123.456')));
    });
  });

  testWidgets('nothing uses the network and nothing goes to preferences', (
    tester,
  ) async {
    final overrides = _NoNetwork();
    HttpOverrides.global = overrides;
    addTearDown(() => HttpOverrides.global = null);
    await pumpQuejas(tester);
    final before = prefs.getKeys();
    await reachLetter(tester);
    expect(opened, isEmpty);
    expect(overrides.attempts, 0);
    expect(prefs.getKeys(), before);
    expect(borradores.saved, isNotNull);
  });

  group('draft', () {
    testWidgets('keeps the theme and the story, never the person', (
      tester,
    ) async {
      await pumpQuejas(tester);
      await reachLetter(tester);
      final saved = jsonEncode(borradores.saved!.toJson());
      expect(jsonDecode(saved), {
        'tema': 'salud',
        'hechos': 'Me negaron la cita con el cardiólogo',
        'peticion': 'Que me asignen la cita',
      });
      expect(saved, isNot(contains('María')));
      expect(saved, isNot(contains('52.123.456')));
      expect(saved, isNot(contains('maria@correo.co')));
      expect(
        find.textContaining('sin tu nombre, tu cédula ni tu dirección'),
        findsOneWidget,
      );
    });

    testWidgets('comes back on the form with the personal fields empty', (
      tester,
    ) async {
      await pumpQuejas(
        tester,
        draft: Borrador(
          tema: QuejaTema.banco,
          hechos: 'Me cobraron dos veces',
          peticion: 'Que me devuelvan la plata',
          radicacion: DateTime(2026, 11, 20),
        ),
      );
      String field(String label) =>
          tester.widget<TextField>(campo(label)).controller!.text;
      expect(field('¿Qué pasó?'), 'Me cobraron dos veces');
      expect(field('¿Qué pides?'), 'Que me devuelvan la plata');
      expect(field('¿A qué banco o aseguradora le escribes?'), isEmpty);
      await tapText(tester, 'Tus datos');
      expect(field('Tu nombre completo'), isEmpty);
      expect(field('Tu cédula'), isEmpty);
      expect(field('Tu correo o dirección'), isEmpty);
      await tapText(tester, 'Ver la carta completa');
      expect(find.textContaining('el 20 de noviembre de 2026'), findsOneWidget);
    });

    testWidgets('Borrar mi carta forgets it', (tester) async {
      await pumpQuejas(tester);
      await reachLetter(tester);
      await tapText(tester, 'Borrar mi carta');
      expect(borradores.saved, isNull);
    });
  });

  group('documents', () {
    testWidgets('with every blank filled, the PDF and the Word file share', (
      tester,
    ) async {
      await pumpQuejas(tester);
      await reachLetter(tester);
      await tapText(tester, 'Descargar PDF');
      await tester.runAsync(() async {
        for (var i = 0; i < 40 && sharer.files.isEmpty; i++) {
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      final (pdf, pdfName, pdfType) = sharer.files.single;
      expect(utf8.decode(pdf.sublist(0, 5)), '%PDF-');
      expect(pdfName, 'derecho-de-peticion.pdf');
      expect(pdfType, 'application/pdf');

      await tapText(tester, 'Descargar Word (.docx)');
      final (docx, docxName, _) = sharer.files.last;
      expect(docxName, 'derecho-de-peticion.docx');
      final xml = utf8.decode(
        ZipDecoder().decodeBytes(docx).findFile('word/document.xml')!.content,
      );
      expect(xml, contains('María Pérez'));
      expect(xml, contains('maria@correo.co'));
    });

    testWidgets('with blanks, the PDF waits and Word keeps them to fill', (
      tester,
    ) async {
      await pumpQuejas(tester);
      await reachForm(tester);
      await fillStory(tester);
      await tapText(tester, 'Ver la carta completa');
      expect(
        find.textContaining('Para el PDF completa lo que está entre corchetes'),
        findsOneWidget,
      );
      final pdfButton = find.widgetWithText(CkButton, 'Descargar PDF');
      await tester.ensureVisible(pdfButton);
      expect(tester.widget<CkButton>(pdfButton).onPressed, isNull);

      await tapText(tester, 'Descargar Word (.docx)');
      final (docx, _, mime) = sharer.files.single;
      expect(
        mime,
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      );
      final xml = utf8.decode(
        ZipDecoder().decodeBytes(docx).findFile('word/document.xml')!.content,
      );
      expect(xml, contains('[Tu nombre]'));
      expect(xml, contains('[Tu cédula]'));
    });
  });

  testWidgets('at Máxima on a 360 dp phone the letter step does not overflow', (
    tester,
  ) async {
    await pumpQuejas(tester, saved: {'mirador.text_size': 'max'});
    tester.view.physicalSize = const Size(720, 1600);
    tester.view.devicePixelRatio = 2;
    await reachLetter(tester);
    expect(find.text('Tu carta está lista'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tapText(tester, 'Seguir: radicar la carta');
    expect(find.text('Radícala'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a filed petition shows the days left and the strip', (
    tester,
  ) async {
    final enviadas = MemoryMisQuejasStore([
      QuejaEnviada(
        id: 1,
        tema: QuejaTema.salud,
        radicacion: DateTime(2026, 11, 13),
        entidad: 'Sanitas',
        radicado: '2026-123456',
      ),
    ]);
    await pumpQuejas(
      tester,
      enviadas: enviadas,
      now: DateTime(2026, 12, 2, 10),
    );
    expect(find.text('Sanitas · EPS o salud'), findsOneWidget);
    expect(find.text('Radicado: 2026-123456'), findsOneWidget);
    expect(find.text('3 días hábiles', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('lunes 7 de diciembre.', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Enviada 13 nov'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const ValueKey('screen-quejas')),
        matching: find.text('Hoy'),
      ),
      findsOneWidget,
    );
    expect(find.text('7 dic'), findsOneWidget);
    expect(
      find.text('El 16 de noviembre fue festivo y no cuenta.'),
      findsOneWidget,
    );
    expect(find.byType(DiasHabilesStrip), findsOneWidget);
    expect(find.text('Quejarme ante la Superintendencia'), findsNothing);
    expect(find.text('Mis quejas'), findsNothing);
  });

  testWidgets('the unanswered block links the tutela help and goes back', (
    tester,
  ) async {
    final enviadas = MemoryMisQuejasStore([
      QuejaEnviada(
        id: 1,
        tema: QuejaTema.salud,
        radicacion: DateTime(2026, 11, 13),
      ),
    ]);
    await pumpQuejas(
      tester,
      enviadas: enviadas,
      now: DateTime(2026, 12, 2, 10),
    );
    expect(find.text('¿Y si no responden?'), findsOneWidget);
    expect(
      find.textContaining('Si pasa el 7 de diciembre sin respuesta'),
      findsOneWidget,
    );
    await tapText(tester, 'Cómo pedir una tutela');
    expect(
      find.text('Para cuando tu salud o tu vida están en riesgo'),
      findsOneWidget,
    );
    await tester.tap(find.widgetWithText(TextButton, 'Quejas'));
    await tester.pumpAndSettle();
    expect(find.text('¿Y si no responden?'), findsOneWidget);
    expect(find.byKey(const ValueKey('revisar-modos')), findsOneWidget);
  });

  testWidgets('marking a queja answered leaves a hairline resolved row', (
    tester,
  ) async {
    final enviadas = MemoryMisQuejasStore([
      QuejaEnviada(
        id: 1,
        tema: QuejaTema.salud,
        radicacion: DateTime(2026, 11, 13),
        entidad: 'Sanitas',
      ),
    ]);
    await pumpQuejas(
      tester,
      enviadas: enviadas,
      now: DateTime(2026, 12, 2, 10),
    );
    await tapText(tester, 'Ya me respondieron');
    expect(find.text('¿Y si no responden?'), findsNothing);
    expect(find.text('Resuelta'), findsOneWidget);
    expect(find.text('Respondida el 2 dic'), findsOneWidget);
    expect(find.text(quejaRespondidaMessage), findsOneWidget);
    expect(enviadas.quejas.single.respondida, DateTime(2026, 12, 2));
    await tapText(tester, 'Quitar');
    expect(enviadas.quejas, isEmpty);
    expect(find.text('Resuelta'), findsNothing);
  });

  testWidgets('a late petition points to the Superintendencia', (tester) async {
    final enviadas = MemoryMisQuejasStore([
      QuejaEnviada(
        id: 1,
        tema: QuejaTema.banco,
        radicacion: DateTime(2026, 10, 1),
      ),
    ]);
    await pumpQuejas(tester, enviadas: enviadas);
    expect(
      find.text(
        'El plazo ya se venció. Si no te respondieron, ve a la '
        'Superintendencia Financiera de Colombia.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Plazo vencido'), findsOneWidget);
    await tapText(tester, 'Quejarme ante la Superintendencia');
    expect(opened, [QuejaTema.banco.canal]);

    await listen(tester);
    expect(
      speaker.spoken.last,
      startsWith('Mis quejas. Banco, crédito o seguro.'),
    );

    await tapText(tester, 'Ya me respondieron');
    expect(enviadas.quejas.single.respondida, isNotNull);
    expect(find.text(quejaRespondidaMessage), findsOneWidget);
  });
}
