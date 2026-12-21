import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../settings/settings.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_tokens.dart';
import 'ciclorrutas_layer.dart';
import 'geo.dart';
import 'paradero.dart';

LatLng _latLng(GeoPoint point) => LatLng(point.latitude, point.longitude);

class ParaderosMap extends StatelessWidget {
  const ParaderosMap({
    required this.origin,
    required this.stops,
    required this.originLabel,
    this.tileProvider,
    super.key,
  });

  static const double height = 220;

  final GeoPoint origin;
  final List<Paradero> stops;
  final String? originLabel;
  final TileProvider? tileProvider;

  String get semanticLabel => originLabel == null
      ? 'Mapa con tu ubicación y los paraderos cercanos'
      : 'Mapa de los paraderos cerca de $originLabel';

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ciclorrutas = CiclorrutasScope.maybeOf(context);
    final bici =
        ciclorrutas != null &&
        context.select<SettingsCubit, bool>(
          (c) => c.state.moves(Movilidad.bici),
        );
    return Semantics(
      container: true,
      label: semanticLabel,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: FlutterMap(
                    options: MapOptions(
                      backgroundColor: CkMapTiles.background(context),
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: [
                          _latLng(origin),
                          for (final stop in stops) _latLng(stop.punto),
                        ],
                        padding: const EdgeInsets.all(36),
                        maxZoom: 17,
                      ),
                      interactionOptions: const InteractionOptions(
                        flags: InteractiveFlag.none,
                      ),
                    ),
                    children: [
                      CkMapTiles.layer(
                        tileProvider: tileProvider,
                        userAgentPackageName: 'com.cerkya.mirador',
                      ),
                      if (bici)
                        CiclorrutasLayer(
                          archivo: ciclorrutas,
                          color: tokens.statusGreen,
                        ),
                      MarkerLayer(
                        markers: [
                          for (final stop in stops)
                            Marker(
                              point: _latLng(stop.punto),
                              width: 20,
                              height: 20,
                              child: _StopPin(
                                color: stop.tipo == ParaderoTipo.troncal
                                    ? tokens.routePill
                                    : tokens.tabBar,
                              ),
                            ),
                          Marker(
                            point: _latLng(origin),
                            width: 28,
                            height: 28,
                            child: _OriginPin(color: tokens.link),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              CkMapAttribution(
                sources: [
                  'OpenStreetMap contributors',
                  if (bici) 'Ciclorrutas IDU',
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StopPin extends StatelessWidget {
  const _StopPin({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
        border: Border.all(color: context.mirador.onRoutePill, width: 3),
      ),
    );
  }
}

class _OriginPin extends StatelessWidget {
  const _OriginPin({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color.withValues(alpha: 0.22),
      ),
      child: Padding(
        padding: const EdgeInsets.all(6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            border: Border.all(color: context.mirador.onRoutePill, width: 3),
          ),
        ),
      ),
    );
  }
}
