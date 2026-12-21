import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/clinicas/clinicas_api.dart';
import 'package:mirador/src/clinicas/clinicas_copy.dart';
import 'package:mirador/src/clinicas/clinicas_cubit.dart';
import 'package:mirador/src/clinicas/clinicas_state.dart';

import 'fakes.dart';

void main() {
  late FakeClinicasApi api;
  late ClinicasCubit cubit;

  setUp(() {
    api = FakeClinicasApi();
    cubit = ClinicasCubit(api);
  });

  tearDown(() => cubit.close());

  test('a found site is enabled, with the cut-off date', () async {
    api.onBuscar = (_, _) async => busqueda([sanRafael]);
    await cubit.buscar('  San   Rafael ', municipio: ' Leticia ');
    expect(api.buscadas, [('San Rafael', 'Leticia')]);
    expect(cubit.state.status, ClinicasStatus.encontrada);
    expect(cubit.state.busqueda, busqueda([sanRafael]));
    expect(cubit.state.spoken, contains(clinicaHabilitadaTitle));
    expect(
      cubit.state.spoken,
      contains('E.S.E. HOSPITAL SAN RAFAEL DE LETICIA'),
    );
    expect(cubit.state.spoken, contains('12 mar. 2026'));
    expect(cubit.state.spoken, contains(clinicaConfirmaMessage));
  });

  test(
    'sends at most 60 characters of a long name, which still match as a prefix',
    () async {
      const largo =
          'ESE HOSPITAL DEPARTAMENTAL SAN RAFAEL DE ZARZAL VALLE DEL CAUCA SEDE PRINCIPAL';
      await cubit.buscar(largo);
      expect(api.buscadas.single.$1, largo.substring(0, 60));
    },
  );

  test(
    'nothing found reads as not found in the REPS, never as not enabled',
    () async {
      await cubit.buscar('Clínica Fantasma');
      expect(cubit.state.status, ClinicasStatus.noEncontrada);
      expect(cubit.state.spoken, contains(clinicaNoEncontradaTitle));
      expect(cubit.state.spoken, contains('Clínica Fantasma'));
    },
  );

  test(
    'sends a NIT with or without separators and an empty town as none',
    () async {
      await cubit.buscar('838.000.096-1', municipio: '  ');
      expect(api.buscadas, [('838.000.096-1', null)]);
    },
  );

  test(
    'asks for more before searching a short name, a partial number or a short town',
    () async {
      await cubit.buscar('ab');
      expect(cubit.state.aviso, clinicasNombreCortoMessage);
      await cubit.buscar('52123456');
      expect(cubit.state.aviso, clinicasNumeroMessage);
      await cubit.buscar('hospital', municipio: 'Bo');
      expect(cubit.state.aviso, clinicasMunicipioCortoMessage);
      expect(api.buscadas, isEmpty);
      expect(cubit.state.status, ClinicasStatus.inicio);
    },
  );

  test('says when there is no internet or the REPS cannot be read', () async {
    api.onBuscar = (_, _) async => throw const ClinicasOffline();
    await cubit.buscar('hospital');
    expect(cubit.state.status, ClinicasStatus.offline);
    expect(cubit.state.spoken, contains(clinicasOfflineMessage));
    api.onBuscar = (_, _) async => throw const ClinicasServerError();
    await cubit.buscar('hospital');
    expect(cubit.state.status, ClinicasStatus.failure);
    expect(cubit.state.spoken, contains(clinicasFailureMessage));
  });

  test(
    'puts an independent professional and a public hospital in plain words',
    () {
      expect(
        clinicaTipo(sanRafael),
        'Clínica, hospital o centro de salud (IPS)',
      );
      expect(clinicaTipo(anaRuiz), 'Profesional de la salud independiente');
      expect(
        clinicaNaturaleza(sanRafael),
        'Pública, Empresa Social del Estado (ESE)',
      );
      expect(clinicaNaturaleza(anaRuiz), 'Privada');
    },
  );
}
