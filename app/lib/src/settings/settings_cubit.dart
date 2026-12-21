import 'package:flutter_bloc/flutter_bloc.dart';

import 'municipio.dart';
import 'settings.dart';
import 'settings_store.dart';

class SettingsCubit extends Cubit<SettingsState> {
  SettingsCubit(this._store) : super(const SettingsState());

  final SettingsStore _store;

  Future<void> load() async {
    final saved = await _store.read();
    if (isClosed) return;
    emit(saved);
  }

  Future<void> setTheme(ThemeChoice value) async {
    emit(state.copyWith(theme: value));
    await _store.saveTheme(value);
  }

  Future<void> setTextSize(TextSize value) async {
    emit(state.copyWith(textSize: value));
    await _store.saveTextSize(value);
  }

  Future<void> setAutoRead(bool value) async {
    emit(state.copyWith(autoRead: value));
    await _store.saveAutoRead(value);
  }

  Future<void> setMovilidad(Set<Movilidad> value) async {
    emit(state.copyWith(movilidad: Set.unmodifiable(value)));
    await _store.saveMovilidad(value);
  }

  Future<void> setMunicipio(Municipio value) async {
    emit(state.copyWith(municipioElegido: value));
    await _store.saveMunicipio(value);
  }

  /// Stops suggesting the nearby town with DIVIPOLA [codigo].
  Future<void> descartarMunicipio(String codigo) async {
    emit(state.copyWith(municipioDescartado: codigo));
    await _store.saveMunicipioDescartado(codigo);
  }
}
