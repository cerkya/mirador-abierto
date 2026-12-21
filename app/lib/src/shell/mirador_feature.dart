import 'package:flutter/widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../compartir/mirador_link.dart';
import 'tabs.dart';

/// A tab of Mirador that owns its screen, its cubits and its spoken text.
abstract class MiradorFeature {
  /// Creates a feature.
  const MiradorFeature();

  /// The tab this feature fills; null when it only provides cubits or lives
  /// inside another feature's screen.
  MiradorTab? get tab => null;

  /// The cubits this feature owns, provided above the whole app.
  List<BlocProvider<dynamic>> providers();

  /// The screen shown while [tab] is selected.
  Widget screen();

  /// The text read aloud for [tab], read from the cubits in [context].
  String spoken(BuildContext context);

  /// Shows [link] on this feature's screen; false when it belongs elsewhere.
  bool abrir(MiradorLink link) => false;

  /// Closes the cubits this feature owns.
  void dispose();
}
