import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

import 'municipio.dart';

enum ThemeChoice {
  auto('Automático', ThemeMode.system),
  light('Claro', ThemeMode.light),
  dark('Oscuro', ThemeMode.dark);

  const ThemeChoice(this.label, this.mode);
  final String label;
  final ThemeMode mode;
}

enum TextSize {
  small('Pequeña', 0.88),
  normal('Normal', null),
  large('Grande', 1.25),
  xlarge('Muy grande', 1.5),
  max('Máxima', 2.0);

  const TextSize(this.label, this.factor);
  final String label;

  /// Null follows the phone's own text size.
  final double? factor;
}

enum Movilidad {
  bus('Bus o TransMilenio', 'Bus', 'Te digo a qué hora pasa'),
  carro('Carro', 'Carro', 'Pico y placa'),
  moto('Moto', 'Moto', 'Pico y placa'),
  bici('Bicicleta', 'Bici', 'Aire y ciclovía'),
  pie('A pie', 'A pie', 'Aire y WiFi gratis');

  const Movilidad(this.label, this.corto, this.sublabel);
  final String label;
  final String corto;
  final String sublabel;
}

class SettingsState extends Equatable {
  const SettingsState({
    this.loaded = false,
    this.theme = ThemeChoice.auto,
    this.textSize = TextSize.normal,
    this.autoRead = false,
    this.installNumber = '',
    this.movilidad,
    this.municipioElegido,
    this.municipioDescartado,
  });

  final bool loaded;
  final ThemeChoice theme;
  final TextSize textSize;
  final bool autoRead;
  final String installNumber;

  /// Null until the person answers how they move; an empty set is an answer.
  final Set<Movilidad>? movilidad;

  /// The town the person picked in Ajustes; null until they pick one.
  final Municipio? municipioElegido;

  /// The DIVIPOLA code of the last nearby town the person said no to.
  final String? municipioDescartado;

  /// The person's town, Bogotá until they pick another.
  Municipio get municipio => municipioElegido ?? Municipio.bogota;

  bool get respondioMovilidad => movilidad != null;

  bool moves(Movilidad how) => movilidad?.contains(how) ?? false;

  SettingsState copyWith({
    bool? loaded,
    ThemeChoice? theme,
    TextSize? textSize,
    bool? autoRead,
    String? installNumber,
    Set<Movilidad>? movilidad,
    Municipio? municipioElegido,
    String? municipioDescartado,
  }) => SettingsState(
    loaded: loaded ?? this.loaded,
    theme: theme ?? this.theme,
    textSize: textSize ?? this.textSize,
    autoRead: autoRead ?? this.autoRead,
    installNumber: installNumber ?? this.installNumber,
    movilidad: movilidad ?? this.movilidad,
    municipioElegido: municipioElegido ?? this.municipioElegido,
    municipioDescartado: municipioDescartado ?? this.municipioDescartado,
  );

  @override
  List<Object?> get props => [
    loaded,
    theme,
    textSize,
    autoRead,
    installNumber,
    movilidad,
    municipioElegido,
    municipioDescartado,
  ];
}
