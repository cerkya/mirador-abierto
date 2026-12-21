import '../mercado/mercado_copy.dart';
import '../paraderos/device_location.dart';
import '../paraderos/geo.dart';
import '../paraderos/paraderos_state.dart';
import 'dinero.dart';
import 'pico_y_placa.dart';
import 'wifi.dart';

const hoyTitle = 'Hoy';

const aireTitle = 'Calidad del aire cerca de ti';
const aireAsk =
    'Para buscar la estación más cercana necesitamos saber dónde estás. '
    'Tu ubicación se queda en tu celular: no la guardamos ni la enviamos.';
const aireNoStationMessage =
    'No hay una estación de aire cerca de ti. Por ahora medimos el aire de Bogotá.';
const aireUnavailableMessage =
    'No pudimos revisar el aire ahora. Intenta más tarde.';
const aireLoadingMessage = 'Revisando el aire…';
const aireSource =
    'Fuente: Red de Monitoreo de Calidad del Aire de Bogotá (RMCAB), '
    'Secretaría Distrital de Ambiente';

const aireSoloUltima =
    'Por ahora solo tenemos la última medición de esta estación.';
const aireLeadBici = 'Aire para pedalear';
const aireLeadPie = 'Aire para caminar';

const wifiTitle = 'WiFi gratis cerca';
const wifiBuscar = usarMiUbicacion;

const wifiAsk =
    'Para buscar las zonas más cercanas necesitamos saber dónde estás. '
    'Tu ubicación se queda en tu celular: no la guardamos ni la enviamos.';
const wifiLoadingMessage =
    'Bajando la lista de zonas WiFi… un momento. Solo la primera vez.';
const wifiOfflineMessage =
    'Para ver las zonas WiFi necesitamos bajar la lista una vez. '
    'Conéctate a internet e intenta otra vez.';
const wifiFailureMessage =
    'No pudimos bajar la lista de zonas WiFi ahora. Intenta en un rato.';
const wifiNoneMessage =
    'No encontramos zonas WiFi gratis cerca de ti. Solo conocemos las que '
    'publican algunas alcaldías y gobernaciones.';
const wifiStraightLine =
    'Las distancias son en línea recta; a pie puede ser un poco más.';
const wifiSource =
    'Fuente: Secretaría General de la Alcaldía Mayor de Bogotá '
    '(datos abiertos, CC BY 4.0)';
const wifiSourceGeneral =
    'Fuente: datos abiertos de alcaldías y gobernaciones de Colombia';

/// The source line under the WiFi results: who published the [shown] points.
String wifiFuenteDe(List<WifiCerca> shown) {
  if (shown.isEmpty) return wifiSourceGeneral;
  final fuentes = <String>{};
  for (final cerca in shown) {
    final fuente = cerca.punto.fuente;
    if (fuente == null) return wifiSource;
    fuentes.add(fuente);
  }
  final nombres = fuentes.toList();
  final lista = nombres.length == 1
      ? nombres.single
      : '${nombres.sublist(0, nombres.length - 1).join(', ')} y ${nombres.last}';
  return 'Fuente: $lista (datos abiertos)';
}

const dineroTitle = 'Dinero hoy';
const dineroTrmHoy = 'Dólar hoy (TRM)';
const dineroTrm = 'Dólar (TRM)';
const dineroUsura = 'Tasa de usura';
const dineroOtras = 'Otras tasas de usura';
const dineroNoDisponible = 'No disponible por ahora';
const dineroDatosAbiertos = '(datos abiertos)';
const dineroLoadingMessage = 'Revisando el dólar y las tasas…';
const dineroOfflineMessage =
    'Para ver el dólar y las tasas necesitamos internet una vez. '
    'Conéctate e intenta otra vez.';
const dineroFailureMessage =
    'No pudimos revisar el dólar y las tasas ahora. Intenta en un rato.';

/// "TRM del 10 de diciembre de 2026", adding that it is not today's when
/// [deHoy] is false.
String dineroTrmFecha(DateTime fecha, {required bool deHoy}) => deHoy
    ? 'TRM del ${fechaLarga(fecha)}'
    : 'TRM del ${fechaLarga(fecha)}, no la de hoy';

/// The kind of credit and the period the usura applies to.
String dineroVigencia(Tasas tasas) =>
    'Consumo y ordinario, del ${fechaLarga(tasas.vigenciaDesde)} al '
    '${fechaLarga(tasas.vigenciaHasta)}';

/// How many more kinds of credit open under "Otras tasas de usura".
String dineroOtrasDetalle(int cuantas) => cuantas == 1
    ? '1 modalidad más de crédito'
    : '$cuantas modalidades más de crédito';

/// The ceilings of one more kind of credit.
String dineroModalidadDetalle(TasaModalidad m) =>
    'Usura ${porcentaje(m.usura)} · Interés bancario corriente '
    '${porcentaje(m.interesBancarioCorriente)}';

/// The warning over a copy the phone could not refresh.
String dineroGuardado(DateTime revisado) =>
    'No pudimos actualizar. Estos son los datos guardados el '
    '${fechaLarga(fechaEnBogota(revisado))}.';

/// Who published what [dinero] shows, or null when it shows nothing.
String? dineroFuente(Dinero dinero) {
  final nombres = {?dinero.trm?.fuente.nombre, ?dinero.tasas?.fuente.nombre};
  return nombres.isEmpty ? null : 'Fuente: ${nombres.join(' y ')}';
}

/// Pesos with their cents, as in "$3.486,37".
String pesosConCentavos(double valor) {
  final centavos = (valor * 100).round();
  return '${pesos(centavos ~/ 100)},${(centavos % 100).toString().padLeft(2, '0')}';
}

/// A percentage with a decimal comma, as in "29,27 %".
String porcentaje(double valor) =>
    '${valor.toStringAsFixed(2).replaceFirst('.', ',')} %';

/// Pesos as Escuchar reads them, as in "3.486 pesos con 37 centavos".
String pesosHablados(double valor) {
  final centavos = (valor * 100).round();
  final enteros = pesos(centavos ~/ 100).substring(1);
  final resto = centavos % 100;
  return resto == 0 ? '$enteros pesos' : '$enteros pesos con $resto centavos';
}

/// A percentage as Escuchar reads it, as in "29,27 por ciento".
String porcentajeHablado(double valor) =>
    '${valor.toStringAsFixed(2).replaceFirst('.', ',')} por ciento';

const picoTitle = 'Pico y placa';

/// The card title in a town other than Bogotá.
String picoTitleEn(String ciudad) => '$picoTitle en $ciudad';
const picoChooseVehicle = 'Elige tu vehículo.';
const picoAskDigit = 'Escribe el último número de la placa.';
const picoDigitLabel = 'Último número de la placa';
const picoAskFirstDigit = 'Escribe el primer número de la placa.';
const picoFirstDigitLabel = 'Primer número de la placa';
const picoPrivacy =
    'El número y el vehículo se quedan en tu celular: no los guardamos ni los enviamos.';
const picoFree = 'Hoy puedes circular todo el día.';
const picoExempt = 'Las motos no tienen pico y placa en Bogotá.';

/// The exempt answer for a [vehiculo] in [ciudad].
String picoExentoEn(Vehiculo vehiculo, String ciudad) {
  final quien = switch (vehiculo) {
    Vehiculo.particular => 'Los carros particulares',
    Vehiculo.taxi => 'Los taxis',
    Vehiculo.moto => 'Las motos',
  };
  return '$quien no tienen pico y placa en $ciudad.';
}

/// The server holds no rules for [ciudad] yet; it never says there are none.
String picoSinDatos(String ciudad) =>
    'Todavía no tenemos el pico y placa de $ciudad.';

/// The server has rules for [ciudad] but none for [vehiculo].
String picoSinDatosVehiculo(Vehiculo vehiculo, String ciudad) {
  final de = switch (vehiculo) {
    Vehiculo.particular => 'carros particulares',
    Vehiculo.taxi => 'taxis',
    Vehiculo.moto => 'motos',
  };
  return 'Todavía no tenemos el pico y placa de $de en $ciudad.';
}

/// The rule the app holds ended on [vigenteHasta].
String picoVencida(DateTime vigenteHasta) =>
    'La regla que tenemos terminó el ${fechaLarga(vigenteHasta)}. '
    'Todavía no conocemos la nueva.';
const picoUnknown =
    'No pude revisar el pico y placa. Mira el decreto o intenta más tarde.';
const picoLoadingMessage = 'Bajando las reglas del pico y placa…';

String picoRestricted(String desde, String hasta) =>
    picoRestrictedFranjas([(desde, hasta)]);

/// "de 7:00 a. m. a 8:30 a. m., de 11:30 a. m. a 2:30 p. m. y de …".
String picoFranjasTexto(List<(String, String)> franjas) {
  final partes = [for (final (desde, hasta) in franjas) 'de $desde a $hasta'];
  return partes.length == 1
      ? partes.single
      : '${partes.sublist(0, partes.length - 1).join(', ')} y ${partes.last}';
}

/// The restricted answer listing every window of the day.
String picoRestrictedFranjas(List<(String, String)> franjas) {
  final frase = 'Hoy NO puedes circular ${picoFranjasTexto(franjas)}';
  return frase.endsWith('.') ? frase : '$frase.';
}

/// Why the phone could not say where the person is.
enum UbicacionProblema { denegada, denegadaSiempre, apagada, sinSenal }

String ubicacionMensaje(UbicacionProblema problema) => switch (problema) {
  UbicacionProblema.denegada =>
    'No pudimos usar tu ubicación. Toca el botón e intenta otra vez.',
  UbicacionProblema.denegadaSiempre =>
    'Mirador no tiene permiso para usar tu ubicación. Puedes darlo en Ajustes '
        'del teléfono.',
  UbicacionProblema.apagada =>
    'El GPS de tu teléfono está apagado. Préndelo y vuelve a intentar.',
  UbicacionProblema.sinSenal =>
    'No pudimos saber dónde estás. Intenta otra vez.',
};

/// The location problem behind [why], or null when the person chose to type.
UbicacionProblema? ubicacionProblemaDe(TypingWhy? why) => switch (why) {
  TypingWhy.denied => UbicacionProblema.denegada,
  TypingWhy.deniedForever => UbicacionProblema.denegadaSiempre,
  TypingWhy.serviceOff => UbicacionProblema.apagada,
  TypingWhy.noFix => UbicacionProblema.sinSenal,
  TypingWhy.chosen || null => null,
};

/// Where the person is when the app already has the permission, without
/// ever asking for it; null when it does not or the phone cannot say.
Future<GeoPoint?> ubicacionSinPreguntar(DeviceLocation location) async {
  try {
    if (await location.check() != LocationAccess.granted) return null;
    return await location.current();
  } on Object {
    return null;
  }
}

/// Asks the phone where the person is. Exactly one of the two is set.
Future<({GeoPoint? punto, UbicacionProblema? problema})> ubicacionActual(
  DeviceLocation location,
) async {
  switch (await location.request()) {
    case LocationAccess.denied:
      return (punto: null, problema: UbicacionProblema.denegada);
    case LocationAccess.deniedForever:
      return (punto: null, problema: UbicacionProblema.denegadaSiempre);
    case LocationAccess.serviceOff:
      return (punto: null, problema: UbicacionProblema.apagada);
    case LocationAccess.granted:
      final punto = await location.current();
      return punto == null
          ? (punto: null, problema: UbicacionProblema.sinSenal)
          : (punto: punto, problema: null);
  }
}
