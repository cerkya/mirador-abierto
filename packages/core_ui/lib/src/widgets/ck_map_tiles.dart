import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';

/// Single shared tile source for every map in the app.
///
/// OpenStreetMap's standard keyless raster server: by policy it asks clients
/// to skip the `{s}` load-balancing subdomains and to identify themselves,
/// both honored below. OSM ships one colorful style, so every tile is toned
/// to greys that follow the app theme: [lightTone] keeps a light grey map,
/// [darkTone] inverts it to a dark grey one. Pins and overlays then carry the
/// only color on the map.
///
/// A caller wanting the raw values (e.g. to assert on them in a test) can
/// read [urlTemplate] directly; everyone building an actual map should use
/// [layer].
class CkMapTiles {
  CkMapTiles._();

  /// OpenStreetMap's standard keyless raster tile server. No `{s}` — OSM's
  /// tile usage policy asks clients not to use the subdomains.
  static const urlTemplate = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';

  /// OSM's tile usage policy requires an identifying user agent.
  static const userAgentPackageName = 'com.cerkya.app';

  /// Highest zoom OSM's standard tile layer renders native tiles for.
  static const maxNativeZoom = 19;

  /// Light theme: luminance scaled into the upper greys, so the map reads as
  /// a quiet light background.
  static const lightTone = <double>[
    0.153072,
    0.514944,
    0.051984,
    0,
    71.4,
    0.153072,
    0.514944,
    0.051984,
    0,
    71.4,
    0.153072,
    0.514944,
    0.051984,
    0,
    71.4,
    0,
    0,
    0,
    1,
    0,
  ];

  /// Dark theme: inverted luminance, so land turns dark grey and roads light.
  static const darkTone = <double>[
    -0.144568,
    -0.486336,
    -0.049096,
    0,
    211,
    -0.144568,
    -0.486336,
    -0.049096,
    0,
    211,
    -0.144568,
    -0.486336,
    -0.049096,
    0,
    211,
    0,
    0,
    0,
    1,
    0,
  ];

  /// Wraps a tile in the tone for the theme of [context].
  static Widget tone(BuildContext context, Widget tile) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    return ColorFiltered(
      colorFilter: ColorFilter.matrix(dark ? darkTone : lightTone),
      child: tile,
    );
  }

  static const _osmLand = <double>[242, 239, 233];

  /// The map's own background: OSM's land colour in the tone of [context],
  /// so the hairline gaps between tiles match the tiles in either theme.
  static Color background(BuildContext context) {
    final m = Theme.of(context).brightness == Brightness.dark
        ? darkTone
        : lightTone;
    final grey =
        (m[0] * _osmLand[0] + m[1] * _osmLand[1] + m[2] * _osmLand[2] + m[4])
            .round()
            .clamp(0, 255);
    return Color.fromARGB(255, grey, grey, grey);
  }

  /// Builds the shared [TileLayer]. Pass [tileProvider] only to inject a fake
  /// in a widget test (mirrors `RequestDetailView.debugMapTileProvider`); real
  /// callers omit it and get flutter_map's own network provider. Another app
  /// sharing these tiles passes its own [userAgentPackageName], as OSM's tile
  /// usage policy asks each client to identify itself.
  static TileLayer layer({
    TileProvider? tileProvider,
    String userAgentPackageName = CkMapTiles.userAgentPackageName,
  }) => TileLayer(
    urlTemplate: urlTemplate,
    subdomains: const [],
    userAgentPackageName: userAgentPackageName,
    maxNativeZoom: maxNativeZoom,
    tileProvider: tileProvider,
    tileBuilder: (context, tile, _) => tone(context, tile),
  );
}
