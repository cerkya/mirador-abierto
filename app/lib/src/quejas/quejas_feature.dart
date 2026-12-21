import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../medicinas/recordatorios.dart';
import '../shell/mirador_feature.dart';
import 'mis_quejas.dart';
import 'mis_quejas_cubit.dart';
import 'quejas_borrador.dart';
import 'quejas_cubit.dart';
import 'quejas_screen.dart';
import 'quejas_state.dart';

/// The text read aloud for the quejas screen, read from the cubits in
/// [context].
String quejasSpoken(BuildContext context) {
  final quejas = context.read<QuejasCubit>().state;
  final mias = context.read<MisQuejasCubit>().state;
  if (quejas.step != QuejasStep.temas || mias.items.isEmpty) {
    return quejas.spoken;
  }
  return '${mias.spoken} ${quejas.spoken}';
}

/// Complaint letters and the deadlines of those filed, shown in Revisar.
class QuejasFeature extends MiradorFeature {
  /// Creates the feature; [now] dates the letters.
  QuejasFeature({
    DateTime Function() now = DateTime.now,
    required QuejasBorradores borradores,
    required MisQuejasStore enviadas,
    required Avisador avisador,
  }) : _quejas = QuejasCubit(now, borradores)..cargar(),
       _misQuejas = MisQuejasCubit(enviadas, now, avisador)..cargar();

  final QuejasCubit _quejas;
  final MisQuejasCubit _misQuejas;

  @override
  List<BlocProvider<dynamic>> providers() => [
    BlocProvider<QuejasCubit>.value(value: _quejas),
    BlocProvider<MisQuejasCubit>.value(value: _misQuejas),
  ];

  @override
  Widget screen() => const QuejasScreen(key: ValueKey('screen-quejas'));

  @override
  String spoken(BuildContext context) => quejasSpoken(context);

  @override
  void dispose() {
    _quejas.close();
    _misQuejas.close();
  }
}
