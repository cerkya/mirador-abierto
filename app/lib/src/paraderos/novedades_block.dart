import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'novedades_models.dart';

/// The service news at the nearest stop: each title with the routes it
/// touches, opening to its detail when tapped. Nothing shows without news.
class NovedadesBlock extends StatelessWidget {
  const NovedadesBlock({required this.novedades, super.key});

  final List<Novedad> novedades;

  @override
  Widget build(BuildContext context) {
    if (novedades.isEmpty) return const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            novedadesTitulo,
            style: TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: context.ck.textPrimary,
            ),
          ),
        ),
        for (final novedad in novedades) ...[
          const SizedBox(height: 10),
          _NovedadItem(novedad: novedad),
        ],
      ],
    );
  }
}

class _NovedadItem extends StatefulWidget {
  const _NovedadItem({required this.novedad});

  final Novedad novedad;

  @override
  State<_NovedadItem> createState() => _NovedadItemState();
}

class _NovedadItemState extends State<_NovedadItem> {
  var _abierta = false;

  @override
  Widget build(BuildContext context) {
    final novedad = widget.novedad;
    final detalle = novedad.detalle;
    final ck = context.ck;
    final tokens = context.mirador;
    return Semantics(
      expanded: detalle == null ? null : _abierta,
      child: MiradorCard(
        padding: const EdgeInsets.all(16),
        onTap: detalle == null
            ? null
            : () => setState(() => _abierta = !_abierta),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Icon(CkIcons.warning, color: tokens.statusAmber),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    novedad.titulo,
                    style: TextStyle(
                      fontSize: 17,
                      height: 1.35,
                      fontWeight: FontWeight.w600,
                      color: ck.textPrimary,
                    ),
                  ),
                ),
              ],
            ),
            if (novedad.rutas.isNotEmpty) ...[
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    novedadesRutas,
                    style: TextStyle(fontSize: 15, color: ck.textPrimary),
                  ),
                  for (final ruta in novedad.rutas)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: tokens.routePill,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        ruta,
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                          color: tokens.onRoutePill,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (detalle != null) ...[
              if (_abierta) ...[
                const SizedBox(height: 10),
                Text(
                  detalle,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.35,
                    color: ck.textPrimary,
                  ),
                ),
              ],
              const SizedBox(height: 10),
              Text(
                _abierta ? novedadesVerMenos : novedadesVerMas,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: tokens.link,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
