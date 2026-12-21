import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../compartir/mirador_link.dart';

/// A link that opened the app, numbered so the same link twice opens twice.
class EnlaceEntrante extends Equatable {
  const EnlaceEntrante(this.link, this.vez);

  final MiradorLink link;
  final int vez;

  @override
  List<Object?> get props => [link, vez];
}

/// The last link that opened the app, read by the shell.
class EnlacesCubit extends Cubit<EnlaceEntrante?> {
  EnlacesCubit() : super(null);

  var _vez = 0;

  /// Opens [route] when it is a Mirador link; false when it is not.
  bool recibir(String route) {
    final link = MiradorLink.parse(route);
    if (link == null) return false;
    emit(EnlaceEntrante(link, ++_vez));
    return true;
  }
}
