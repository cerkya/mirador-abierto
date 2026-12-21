import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'recordatorios.dart';

const recordatorioTitulo = 'Hora de tu medicina';

/// The next moment [hora] happens after [now], in [now]'s time zone.
tz.TZDateTime siguienteHora(HoraDelDia hora, tz.TZDateTime now) {
  final today = tz.TZDateTime(
    now.location,
    now.year,
    now.month,
    now.day,
    hora.hora,
    hora.minuto,
  );
  return today.isAfter(now) ? today : today.add(const Duration(days: 1));
}

/// When a one-off notice due at [cuando] rings, in [now]'s time zone; null
/// when that moment is not after [now].
tz.TZDateTime? momentoDelAviso(DateTime cuando, tz.TZDateTime now) {
  final momento = tz.TZDateTime(
    now.location,
    cuando.year,
    cuando.month,
    cuando.day,
    cuando.hour,
    cuando.minute,
  );
  return momento.isAfter(now) ? momento : null;
}

/// What the notification says. On iOS the lock screen cannot hide the body,
/// so it never names the medicine.
String cuerpoDelAviso(
  Recordatorio recordatorio,
  HoraDelDia hora,
  TargetPlatform platform,
) => platform == TargetPlatform.iOS
    ? 'Es hora de tu medicina'
    : '${recordatorio.medicina} · ${hora.etiqueta}';

/// Daily reminders as local notifications. The lock screen never shows the
/// medicine name.
class LocalAvisador implements Avisador {
  LocalAvisador([FlutterLocalNotificationsPlugin? plugin])
    : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  final FlutterLocalNotificationsPlugin _plugin;
  tz.Location? _bogota;

  static const _channel = AndroidNotificationDetails(
    'recordatorios',
    'Recordatorios de medicinas',
    channelDescription: 'Te avisa a la hora de tomar una medicina.',
    importance: Importance.high,
    priority: Priority.high,
    visibility: NotificationVisibility.private,
  );

  static const _canalUnico = AndroidNotificationDetails(
    'plazos',
    'Plazos de tus quejas',
    channelDescription: 'Te avisa cuando vence el plazo de una queja.',
    importance: Importance.high,
    priority: Priority.high,
    visibility: NotificationVisibility.private,
  );

  Future<tz.Location> _ready() async {
    final ready = _bogota;
    if (ready != null) return ready;
    tz_data.initializeTimeZones();
    final bogota = tz.getLocation('America/Bogota');
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    return _bogota = bogota;
  }

  @override
  Future<bool> pedirPermiso() async {
    await _ready();
    final granted = switch (defaultTargetPlatform) {
      TargetPlatform.android =>
        await _plugin
            .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin
            >()
            ?.requestNotificationsPermission(),
      TargetPlatform.iOS =>
        await _plugin
            .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin
            >()
            ?.requestPermissions(alert: true, sound: true),
      _ => false,
    };
    return granted ?? false;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >();

  @override
  Future<bool> horaExacta() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    await _ready();
    return await _android?.canScheduleExactNotifications() ?? false;
  }

  @override
  Future<bool> pedirHoraExacta() async {
    if (defaultTargetPlatform != TargetPlatform.android) return true;
    await _ready();
    await _android?.requestExactAlarmsPermission();
    return horaExacta();
  }

  @override
  Future<void> programar(Recordatorio recordatorio) async {
    final bogota = await _ready();
    final now = tz.TZDateTime.now(bogota);
    final exact = await horaExacta();
    for (final (i, hora) in recordatorio.horas.indexed) {
      await _plugin.zonedSchedule(
        id: recordatorio.avisos[i],
        scheduledDate: siguienteHora(hora, now),
        title: recordatorioTitulo,
        body: cuerpoDelAviso(recordatorio, hora, defaultTargetPlatform),
        notificationDetails: const NotificationDetails(
          android: _channel,
          iOS: DarwinNotificationDetails(),
        ),
        androidScheduleMode: exact
            ? AndroidScheduleMode.exactAllowWhileIdle
            : AndroidScheduleMode.inexactAllowWhileIdle,
        matchDateTimeComponents: DateTimeComponents.time,
      );
    }
  }

  @override
  Future<void> cancelar(Recordatorio recordatorio) async {
    await _ready();
    for (final id in recordatorio.avisos) {
      await _plugin.cancel(id: id);
    }
  }

  @override
  Future<void> programarUnico(AvisoUnico aviso) async {
    final bogota = await _ready();
    final momento = momentoDelAviso(aviso.cuando, tz.TZDateTime.now(bogota));
    if (momento == null) return;
    final exact = await horaExacta();
    await _plugin.zonedSchedule(
      id: aviso.id,
      scheduledDate: momento,
      title: aviso.titulo,
      body: aviso.cuerpo,
      notificationDetails: const NotificationDetails(
        android: _canalUnico,
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: exact
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle,
    );
  }

  @override
  Future<void> cancelarUnico(int id) async {
    await _ready();
    await _plugin.cancel(id: id);
  }
}
