import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'buses_models.dart';
import 'paradero.dart';

/// The map of a route's buses heading to the person's stop, with a plain
/// summary under it. With no buses, or when they could not be asked, it says
/// so in words and draws no map. With [onOcultar] it ends in «Ocultar mapa»;
/// without it, the button that opened it closes it.
class BusesMapa extends StatelessWidget {
  const BusesMapa({
    required this.parada,
    required this.buses,
    this.onOcultar,
    this.tileProvider,
    super.key,
  });

  static const double height = 240;

  final Paradero parada;
  final BusesRuta buses;
  final VoidCallback? onOcultar;
  final TileProvider? tileProvider;

  String get _mensaje => switch (buses.estado) {
    BusesEstado.cargando => busesCargando,
    BusesEstado.falla => busesFalla,
    BusesEstado.listo when buses.buses.isEmpty => busesSinBuses(buses.ruta),
    BusesEstado.listo =>
      '${busesResumen(buses.ruta, buses.buses)} $busesCadaCuanto',
  };

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final conMapa = buses.estado == BusesEstado.listo && buses.buses.isNotEmpty;
    return MiradorCard(
      key: const ValueKey('buses-mapa'),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: Text(
              busesTitulo(buses.ruta),
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w600,
                color: ck.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (conMapa) ...[
            _Mapa(parada: parada, buses: buses, tileProvider: tileProvider),
            const SizedBox(height: 12),
          ],
          Semantics(
            liveRegion: true,
            child: Text(
              _mensaje,
              style: TextStyle(
                fontSize: 16,
                height: 1.45,
                color: ck.textPrimary,
              ),
            ),
          ),
          if (onOcultar case final ocultar?) ...[
            const SizedBox(height: 12),
            CkButton(
              label: busesOcultar,
              icon: CkIcons.close,
              variant: CkButtonVariant.secondary,
              fullWidth: true,
              onPressed: ocultar,
            ),
          ],
        ],
      ),
    );
  }
}

class _Mapa extends StatelessWidget {
  const _Mapa({
    required this.parada,
    required this.buses,
    required this.tileProvider,
  });

  final Paradero parada;
  final BusesRuta buses;
  final TileProvider? tileProvider;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final aqui = LatLng(parada.punto.latitude, parada.punto.longitude);
    final puntos = [for (final b in buses.buses) LatLng(b.lat, b.lon)];
    return Semantics(
      container: true,
      label:
          'Mapa con tu parada, ${parada.nombre}, y los buses '
          '${buses.ruta} en camino',
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: SizedBox(
          height: BusesMapa.height,
          child: Stack(
            children: [
              ExcludeSemantics(
                child: IgnorePointer(
                  child: FlutterMap(
                    key: ValueKey(Object.hashAll(buses.buses)),
                    options: MapOptions(
                      backgroundColor: CkMapTiles.background(context),
                      initialCameraFit: CameraFit.coordinates(
                        coordinates: [aqui, ...puntos],
                        padding: const EdgeInsets.all(36),
                        maxZoom: 16,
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
                      MarkerLayer(
                        markers: [
                          for (var i = 0; i < puntos.length; i++)
                            Marker(
                              key: ValueKey('bus-$i'),
                              point: puntos[i],
                              width: 26,
                              height: 26,
                              child: _BusPin(color: tokens.routePill),
                            ),
                          Marker(
                            key: const ValueKey('buses-parada'),
                            point: aqui,
                            width: 28,
                            height: 28,
                            child: _ParadaPin(color: tokens.link),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const CkMapAttribution(),
            ],
          ),
        ),
      ),
    );
  }
}

class _BusPin extends StatelessWidget {
  const _BusPin({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.mirador.onRoutePill, width: 3),
      ),
    );
  }
}

class _ParadaPin extends StatelessWidget {
  const _ParadaPin({required this.color});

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
