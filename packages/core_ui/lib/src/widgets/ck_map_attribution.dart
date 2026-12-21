import 'package:flutter/material.dart';

import '../resources/ck_radius.dart';
import '../resources/ck_scheme.dart';
import '../resources/ck_text_styles.dart';

/// Tile-source credit for every map in the app, in the bottom-leading corner.
///
/// Replaces flutter_map's own `RichAttributionWidget`, which hardcodes
/// `tooltip: 'flutter_map'` and `tooltip: 'Attributions'`. Tooltips become
/// accessibility labels, so a screen reader read a library name and an English
/// word aloud in a Spanish-only app (caught on device with `uiautomator dump`).
/// `SimpleAttributionWidget` is no better — it renders a literal
/// `Text('flutter_map | © ')`.
///
/// Drop it into `FlutterMap.children`; it is a plain widget stacked over the
/// tiles, so it needs no flutter_map types itself even though core_ui now
/// depends on flutter_map for [CkMapTiles], the shared tile-layer builder.
class CkMapAttribution extends StatelessWidget {
  /// Credited sources, joined with a middle dot.
  ///
  /// Every map now runs on [CkMapTiles]' keyless OSM tiles, so the default is
  /// OSM's own required wording, "OpenStreetMap contributors" — Carto is no
  /// longer a tile source and must not be credited.
  final List<String> sources;

  const CkMapAttribution({
    super.key,
    this.sources = const ['OpenStreetMap contributors'],
  });

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Align(
      alignment: AlignmentDirectional.bottomStart,
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: Semantics(
          label: 'Créditos del mapa',
          readOnly: true,
          // The line below repeats the sources; without this the reader would
          // announce the label and then the same text again.
          excludeSemantics: true,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: ck.surface.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(CkRadius.sm),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                '© ${sources.join(' · ')}',
                style: CkTextStyles.labelSmall.copyWith(
                  color: ck.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
