import 'package:flutter_bloc/flutter_bloc.dart';

/// What the Revisar tab is checking.
enum RevisarMode { empresa, medicina, obra, clinica, queja }

class RevisarModeCubit extends Cubit<RevisarMode> {
  RevisarModeCubit() : super(RevisarMode.empresa);

  void choose(RevisarMode mode) => emit(mode);
}
