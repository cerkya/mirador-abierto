import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../clinicas/clinicas_api.dart';
import '../clinicas/clinicas_cubit.dart';
import '../compartir/mirador_link.dart';
import '../medicinas/medicina_catalog.dart';
import '../medicinas/medicinas_cubit.dart';
import '../medicinas/recordatorios.dart';
import '../medicinas/recordatorios_cubit.dart';
import '../medicinas/registro_ocr.dart';
import '../obras/obras_api.dart';
import '../obras/obras_cubit.dart';
import '../obras/obras_seguidas.dart';
import '../quejas/quejas_feature.dart';
import '../revisar/revisar_hub.dart';
import '../revisar/revisar_mode_cubit.dart';
import '../shell/mirador_feature.dart';
import '../shell/tabs.dart';
import 'empresas_api.dart';
import 'revisar_cubit.dart';

/// The Revisar tab: company, medicine, public works and health provider
/// checks.
class RevisarFeature extends MiradorFeature {
  /// Creates the feature on top of [empresas] and [medicinas]; [lector]
  /// reads medicine boxes, and medicine reminders live in [recordatorios]
  /// and ring through [avisador].
  RevisarFeature({
    required EmpresasApi empresas,
    required MedicinaCatalog medicinas,
    required ObrasApi obras,
    required ClinicasApi clinicas,
    required ObrasSeguidasStore seguidas,
    required RecordatoriosStore recordatorios,
    required Avisador avisador,
    LectorDeCaja lector = const CamaraLectorDeCaja(),
  }) : _revisar = RevisarCubit(empresas),
       _medicinas = MedicinasCubit(medicinas, lector: lector),
       _obras = ObrasCubit(obras, seguidas)..cargar(),
       _clinicas = ClinicasCubit(clinicas),
       _recordatorios = RecordatoriosCubit(recordatorios, avisador)..cargar(),
       _mode = RevisarModeCubit();

  final RevisarCubit _revisar;
  final MedicinasCubit _medicinas;
  final ObrasCubit _obras;
  final ClinicasCubit _clinicas;
  final RecordatoriosCubit _recordatorios;
  final RevisarModeCubit _mode;

  @override
  MiradorTab get tab => MiradorTab.revisar;

  @override
  List<BlocProvider<dynamic>> providers() => [
    BlocProvider<RevisarCubit>.value(value: _revisar),
    BlocProvider<MedicinasCubit>.value(value: _medicinas),
    BlocProvider<ObrasCubit>.value(value: _obras),
    BlocProvider<ClinicasCubit>.value(value: _clinicas),
    BlocProvider<RecordatoriosCubit>.value(value: _recordatorios),
    BlocProvider<RevisarModeCubit>.value(value: _mode),
  ];

  @override
  Widget screen() => const RevisarHub(key: ValueKey('screen-revisar'));

  @override
  String spoken(BuildContext context) =>
      switch (context.read<RevisarModeCubit>().state) {
        RevisarMode.empresa => context.read<RevisarCubit>().state.spoken,
        RevisarMode.medicina => context.read<MedicinasCubit>().state.spoken,
        RevisarMode.obra => context.read<ObrasCubit>().state.spoken,
        RevisarMode.clinica => context.read<ClinicasCubit>().state.spoken,
        RevisarMode.queja => quejasSpoken(context),
      };

  @override
  bool abrir(MiradorLink link) {
    switch (link) {
      case ObraLink(:final id):
        _mode.choose(RevisarMode.obra);
        _obras.abrir(id);
      case PlataLink(:final ciudad):
        _mode.choose(RevisarMode.obra);
        _obras.buscar(ciudad);
      case EmpresaLink(:final nit):
        _mode.choose(RevisarMode.empresa);
        _revisar.search(nit);
      case PreciosLink():
        return false;
    }
    return true;
  }

  @override
  void dispose() {
    _revisar.close();
    _medicinas.close();
    _obras.close();
    _clinicas.close();
    _mode.close();
  }
}
