import 'dart:convert';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../settings/municipio.dart';
import 'hoy_apis.dart';
import 'hoy_copy.dart';
import 'pico_y_placa.dart';
import 'pico_y_placa_store.dart';

enum PicoYPlacaStatus { loading, ready }

class PicoYPlacaState extends Equatable {
  const PicoYPlacaState({
    this.status = PicoYPlacaStatus.loading,
    this.bogota = true,
    this.ciudad = 'Bogotá',
    this.vehiculo,
    this.digito,
    this.primerDigito,
    this.pide,
    this.resultado,
    this.vigenteDesde,
    this.vigenteHasta,
    this.fuenteNombre,
    this.fuenteUrl,
  });

  final PicoYPlacaStatus status;

  /// Whether the card is for Bogotá, the town it has always answered for.
  final bool bogota;

  /// The city the card answers for.
  final String ciudad;
  final Vehiculo? vehiculo;
  final int? digito;
  final int? primerDigito;

  /// The number of the plate the card needs, or null when it needs none.
  final DigitoPlaca? pide;

  /// Null while the person still has to choose a vehicle or type the digit.
  final PicoYPlacaResultado? resultado;
  final DateTime? vigenteDesde;
  final DateTime? vigenteHasta;
  final String? fuenteNombre;
  final String? fuenteUrl;

  /// The card title: the city is named only when it is not Bogotá.
  String get titulo => bogota ? picoTitle : picoTitleEn(ciudad);

  /// The sentence that answers the question, or null when nothing can be said
  /// yet.
  String? get respuesta => switch (resultado) {
    final PicoYPlacaRestringido r => picoRestrictedFranjas([
      for (final f in r.franjas) (horaCorta(f.desde), horaCorta(f.hasta)),
    ]),
    PicoYPlacaLibre(exento: true) => picoExentoEn(
      vehiculo ?? Vehiculo.moto,
      ciudad,
    ),
    PicoYPlacaLibre() => picoFree,
    PicoYPlacaVencida(:final vigenteHasta) => picoVencida(vigenteHasta),
    PicoYPlacaSinReglas(deVehiculo: true) => picoSinDatosVehiculo(
      vehiculo ?? Vehiculo.particular,
      ciudad,
    ),
    PicoYPlacaSinReglas() => picoSinDatos(ciudad),
    PicoYPlacaNoSePudo() => picoUnknown,
    null => null,
  };

  /// What the person has still to do before there is an answer.
  String? get pendiente {
    if (status == PicoYPlacaStatus.loading) return picoLoadingMessage;
    if (vehiculo == null) return picoChooseVehicle;
    return switch (pide) {
      DigitoPlaca.ultimo when digito == null => picoAskDigit,
      DigitoPlaca.primero when primerDigito == null => picoAskFirstDigit,
      _ => null,
    };
  }

  String? get vigenteDesdeTexto {
    final desde = vigenteDesde;
    if (desde == null || resultado is PicoYPlacaVencida) return null;
    final hasta = vigenteHasta;
    return hasta == null
        ? 'Reglas vigentes desde ${fechaLarga(desde)}'
        : 'Reglas vigentes desde ${fechaLarga(desde)} '
              'hasta ${fechaLarga(hasta)}';
  }

  /// What Escuchar reads for the card as it is now.
  String get spoken {
    final partes = [
      '$titulo.',
      respuesta ?? pendiente ?? picoUnknown,
      if (vigenteDesdeTexto != null) '$vigenteDesdeTexto.',
      if (fuenteNombre != null) '$fuenteNombre.',
    ];
    return partes.join(' ');
  }

  @override
  List<Object?> get props => [
    status,
    bogota,
    ciudad,
    vehiculo,
    digito,
    primerDigito,
    pide,
    resultado,
    vigenteDesde,
    vigenteHasta,
    fuenteNombre,
    fuenteUrl,
  ];
}

class PicoYPlacaCubit extends Cubit<PicoYPlacaState> {
  PicoYPlacaCubit(this._api, this._store, {DateTime Function()? now})
    : _now = now ?? DateTime.now,
      super(const PicoYPlacaState());

  final PicoYPlacaApi _api;
  final PicoYPlacaStore _store;
  final DateTime Function() _now;
  Municipio _municipio = Municipio.bogota;
  ReglasPicoYPlaca? _reglas;
  bool _sinDatos = false;
  Vehiculo? _vehiculo;
  int? _digito;
  int? _primerDigito;
  bool _opened = false;
  bool _fetched = false;
  Future<void>? _download;

  bool get _enBogota => _municipio.codigo == Municipio.bogota.codigo;

  /// Opens the card for [municipio]: the saved choice and that town's saved
  /// rules at once, then fresh rules. Another town starts over.
  Future<void> ensureLoaded({Municipio municipio = Municipio.bogota}) async {
    if (!_opened) {
      _opened = true;
      _vehiculo = _store.vehiculo;
      _digito = _store.digito;
      _primerDigito = _store.primerDigito;
      _abrir(municipio);
    } else if (municipio.codigo != _municipio.codigo) {
      _abrir(municipio);
    } else if (_reglas != null) {
      _publish(PicoYPlacaStatus.ready);
    }
    if (_fetched) return;
    await (_download ??= _descargar());
  }

  void _abrir(Municipio municipio) {
    _municipio = municipio;
    _fetched = false;
    _download = null;
    _sinDatos = false;
    _reglas = _savedReglas();
    _publish(
      _reglas == null ? PicoYPlacaStatus.loading : PicoYPlacaStatus.ready,
    );
  }

  Future<void> _descargar() {
    late final Future<void> download;
    download = _fetch(_municipio).whenComplete(() {
      if (identical(_download, download)) _download = null;
    });
    return download;
  }

  Future<void> _fetch(Municipio municipio) async {
    final codigo = municipio.codigo;
    final bogota = codigo == Municipio.bogota.codigo;
    bool vigente() => codigo == _municipio.codigo;
    try {
      final bajadas = await _api.reglas(municipio: bogota ? null : codigo);
      if (!vigente()) return;
      _fetched = true;
      _sinDatos = false;
      _reglas = bajadas.reglas;
      await (bogota
          ? _store.saveReglas(bajadas.texto)
          : _store.saveReglasDe(codigo, bajadas.texto));
    } on PicoYPlacaSinDatos {
      if (!vigente()) return;
      _fetched = true;
      _sinDatos = true;
      _reglas = null;
    } on Object {
      if (!vigente()) return;
      _fetched = false;
    }
    if (isClosed || !vigente()) return;
    _publish(PicoYPlacaStatus.ready);
  }

  Future<void> chooseVehiculo(Vehiculo vehiculo) async {
    _vehiculo = vehiculo;
    await _store.saveVehiculo(vehiculo);
    if (isClosed) return;
    _publish(state.status);
  }

  /// Keeps the last digit of [raw] only when it is a single digit; an empty or
  /// invalid text clears it.
  Future<void> setDigito(String raw) async {
    final digito = _leerDigito(raw);
    _digito = digito;
    await _store.saveDigito(digito);
    if (isClosed) return;
    _publish(state.status);
  }

  /// Keeps the first digit of the plate from [raw] only when it is a single
  /// digit; an empty or invalid text clears it.
  Future<void> setPrimerDigito(String raw) async {
    final digito = _leerDigito(raw);
    _primerDigito = digito;
    await _store.savePrimerDigito(digito);
    if (isClosed) return;
    _publish(state.status);
  }

  static int? _leerDigito(String raw) {
    final text = raw.trim();
    return RegExp(r'^\d$').hasMatch(text) ? int.parse(text) : null;
  }

  ReglasPicoYPlaca? _savedReglas() {
    final texto = _enBogota
        ? _store.reglas
        : _store.reglasDe(_municipio.codigo);
    if (texto == null) return null;
    try {
      return parseReglas(jsonDecode(texto));
    } on Object {
      return null;
    }
  }

  void _publish(PicoYPlacaStatus status) {
    final vehiculo = _vehiculo;
    final regla = vehiculo == null ? null : _reglas?.para(vehiculo);
    var pide = vehiculo == null ? null : digitoQuePide(regla, vehiculo);
    PicoYPlacaResultado? resultado;
    if (status == PicoYPlacaStatus.ready && _sinDatos) {
      resultado = const PicoYPlacaSinReglas();
      pide = null;
    } else if (status == PicoYPlacaStatus.ready &&
        vehiculo != null &&
        regla == null &&
        _reglas != null &&
        !_enBogota) {
      resultado = const PicoYPlacaSinReglas(deVehiculo: true);
      pide = null;
    } else if (status == PicoYPlacaStatus.ready && vehiculo != null) {
      final calculado = calcularPicoYPlaca(
        _reglas,
        vehiculo,
        _digito,
        fechaEnBogota(_now()),
        primerDigito: _primerDigito,
      );
      final falta = switch (pide) {
        DigitoPlaca.ultimo => _digito == null,
        DigitoPlaca.primero => _primerDigito == null,
        null => false,
      };
      if (calculado is PicoYPlacaVencida) {
        resultado = calculado;
        pide = null;
      } else if (!falta) {
        resultado = calculado;
      }
    }
    emit(
      PicoYPlacaState(
        status: status,
        bogota: _enBogota,
        ciudad: _enBogota ? 'Bogotá' : _reglas?.ciudad ?? _municipio.consulta,
        vehiculo: vehiculo,
        digito: _digito,
        primerDigito: _primerDigito,
        pide: pide,
        resultado: resultado,
        vigenteDesde: regla?.vigenteDesde,
        vigenteHasta: regla?.vigenteHasta,
        fuenteNombre: regla?.fuenteNombre,
        fuenteUrl: regla?.fuenteUrl,
      ),
    );
  }
}
