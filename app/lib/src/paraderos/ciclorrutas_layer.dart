import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import 'ciclorrutas_api.dart';
import 'ciclorrutas_archivo.dart';

/// Makes the bike lanes file available to every map below it.
class CiclorrutasScope extends InheritedWidget {
  const CiclorrutasScope({
    required this.archivo,
    required super.child,
    super.key,
  });

  final ArchivoCiclorrutas archivo;

  /// The lanes file above [context], or null when none was provided.
  static ArchivoCiclorrutas? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CiclorrutasScope>()?.archivo;

  @override
  bool updateShouldNotify(CiclorrutasScope oldWidget) =>
      archivo != oldWidget.archivo;
}

/// Draws, inside a [FlutterMap], the stored bike lanes that touch the visible
/// area. It loads the file the first time it is shown; the area is cut on the
/// phone, so nothing about the view is sent. With no file it draws nothing.
class CiclorrutasLayer extends StatefulWidget {
  const CiclorrutasLayer({
    required this.archivo,
    required this.color,
    super.key,
  });

  final ArchivoCiclorrutas archivo;
  final Color color;

  @override
  State<CiclorrutasLayer> createState() => _CiclorrutasLayerState();
}

class _CiclorrutasLayerState extends State<CiclorrutasLayer> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.archivo.cargar());
  }

  @override
  Widget build(BuildContext context) {
    final visible = MapCamera.of(context).visibleBounds;
    return ValueListenableBuilder<RedCiclorrutas?>(
      valueListenable: widget.archivo.red,
      builder: (context, red, _) => PolylineLayer(
        polylines: [
          for (final linea
              in red?.en(
                    sur: visible.south,
                    oeste: visible.west,
                    norte: visible.north,
                    este: visible.east,
                  ) ??
                  const <Ciclorruta>[])
            Polyline(
              points: [
                for (final p in linea.puntos) LatLng(p.latitude, p.longitude),
              ],
              color: widget.color,
              strokeWidth: 4,
            ),
        ],
      ),
    );
  }
}
