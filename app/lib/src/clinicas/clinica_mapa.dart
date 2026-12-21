import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../ui/mirador_tokens.dart';
import 'clinica.dart';

class ClinicaMapa extends StatelessWidget {
  const ClinicaMapa({required this.clinica, super.key});

  final Clinica clinica;

  @visibleForTesting
  static TileProvider? debugTileProvider;

  static const double height = 150;

  @override
  Widget build(BuildContext context) {
    final centro = LatLng(clinica.latitud!, clinica.longitud!);
    return Semantics(
      label: 'Mapa con la ubicación de ${clinica.prestador}',
      image: true,
      excludeSemantics: true,
      child: SizedBox(
        height: height,
        child: IgnorePointer(
          child: FlutterMap(
            options: MapOptions(
              backgroundColor: CkMapTiles.background(context),
              initialCenter: centro,
              initialZoom: 16,
              interactionOptions: const InteractionOptions(
                flags: InteractiveFlag.none,
              ),
            ),
            children: [
              CkMapTiles.layer(
                tileProvider: debugTileProvider,
                userAgentPackageName: 'com.cerkya.mirador',
              ),
              MarkerLayer(
                markers: [
                  Marker(
                    point: centro,
                    width: 40,
                    height: 48,
                    alignment: Alignment.topCenter,
                    child: Icon(
                      CkIcons.location,
                      key: const ValueKey('clinica-pin'),
                      size: 40,
                      color: context.mirador.statusRed,
                    ),
                  ),
                ],
              ),
              const CkMapAttribution(),
            ],
          ),
        ),
      ),
    );
  }
}
