import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../paraderos/salidas_models.dart';
import '../ui/horario_tag.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'rutas_copy.dart';
import 'rutas_models.dart';
import 'rutas_vista.dart';

const _tabular = [FontFeature.tabularFigures()];
const _railWidth = 28.0;
const _timeWidth = 84.0;
const _nodeY = 13.0;

/// Whether the text is large enough that times stack above the steps.
bool textoGrande(BuildContext context) =>
    MediaQuery.textScalerOf(context).scale(10) > 10;

/// The route code on the token pair of its service; never the feed colour.
class RutaPill extends StatelessWidget {
  const RutaPill({required this.bus, super.key});

  final TramoBus bus;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final (fill, ink) = switch (bus.servicio) {
      Servicio.troncal => (tokens.routePill, tokens.onRoutePill),
      Servicio.zonal ||
      Servicio.alimentador => (tokens.chosen, tokens.onChosen),
      null => (context.ck.surface, context.ck.textPrimary),
    };
    final texto = bus.ruta.isEmpty ? (servicioTexto(bus) ?? 'Bus') : bus.ruta;
    return Container(
      constraints: const BoxConstraints(minWidth: 36, minHeight: 26),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(6),
        border: bus.servicio == null
            ? Border.all(color: context.ck.controlBorder)
            : null,
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          texto,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
        ),
      ),
    );
  }
}

/// The note that these are timetables; the «Horario» tag sits beside the
/// minutes of the first option.
class RutasHorarioNota extends StatelessWidget {
  const RutasHorarioNota({super.key});

  @override
  Widget build(BuildContext context) => Text(
    rutasHorarios,
    style: TextStyle(fontSize: 15, color: context.ck.textSecondary),
  );
}

/// The options the person can still catch: the first open, the rest under
/// «Otras opciones».
class RutasResultados extends StatelessWidget {
  const RutasResultados({required this.vistas, required this.ahora, super.key});

  final List<OpcionVista> vistas;
  final DateTime ahora;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const RutasHorarioNota(),
        const SizedBox(height: 12),
        MiradorCard(
          key: const ValueKey('rutas-opcion-1'),
          radius: 28,
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Resumen(
                vista: vistas.first,
                numero: 1,
                ahora: ahora,
                llegaPrimero: vistas.length > 1,
              ),
              const SizedBox(height: 16),
              Divider(height: 1, color: context.mirador.hairline),
              const SizedBox(height: 14),
              _Pasos(vista: vistas.first),
            ],
          ),
        ),
        if (vistas.length > 1) ...[
          const SizedBox(height: 22),
          Semantics(
            header: true,
            child: Text(
              rutasOtrasOpciones,
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: ck.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (var i = 1; i < vistas.length; i++) ...[
            _OpcionPlegada(
              key: ValueKey('rutas-opcion-${i + 1}'),
              vista: vistas[i],
              numero: i + 1,
              ahora: ahora,
            ),
            const SizedBox(height: 8),
          ],
        ],
      ],
    );
  }
}

class _Resumen extends StatelessWidget {
  const _Resumen({
    required this.vista,
    required this.numero,
    required this.ahora,
    required this.llegaPrimero,
  });

  final OpcionVista vista;
  final int numero;
  final DateTime ahora;
  final bool llegaPrimero;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final linea = TextStyle(
      fontSize: 16,
      height: 1.4,
      fontWeight: FontWeight.w500,
      color: ck.textPrimary,
    );
    return Semantics(
      container: true,
      label: opcionHablada(vista, numero),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (llegaPrimero)
            Text(
              rutasLlegaPrimero,
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: ck.textSecondary,
              ),
            ),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10,
            runSpacing: 4,
            children: [
              Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: '${vista.totalMinutos}',
                      style: const TextStyle(
                        fontSize: 44,
                        height: 1.1,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -1.5,
                        fontFeatures: _tabular,
                      ),
                    ),
                    const TextSpan(
                      text: ' min',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
                key: ValueKey('rutas-total-$numero'),
                style: TextStyle(color: ck.textPrimary),
              ),
              const HorarioTag(onCard: true),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            runSpacing: 2,
            children: [
              Text(
                '${salidaTexto(vista)}'
                '${vista.salDesdeTi ? ' ${enMinutos(vista, ahora)}' : ''}',
                style: linea,
              ),
              Text(llegasTexto(vista), style: linea),
            ],
          ),
          const SizedBox(height: 10),
          _Linea(vista: vista),
        ],
      ),
    );
  }
}

class _Linea extends StatelessWidget {
  const _Linea({required this.vista});

  final OpcionVista vista;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final buses = vista.opcion.buses;
    final style = TextStyle(fontSize: 15, color: ck.textSecondary);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        for (var i = 0; i < buses.length; i++) ...[
          if (i > 0)
            Icon(CkIcons.chevronRight, size: 16, color: ck.textSecondary),
          RutaPill(bus: buses[i]),
        ],
        if (buses.isEmpty)
          Icon(CkIcons.directionsWalk, size: 18, color: ck.textSecondary),
        Text(lineaDetalle(vista), style: style),
      ],
    );
  }
}

class _OpcionPlegada extends StatefulWidget {
  const _OpcionPlegada({
    required this.vista,
    required this.numero,
    required this.ahora,
    super.key,
  });

  final OpcionVista vista;
  final int numero;
  final DateTime ahora;

  @override
  State<_OpcionPlegada> createState() => _OpcionPlegadaState();
}

class _OpcionPlegadaState extends State<_OpcionPlegada> {
  bool _abierta = false;

  void _cambiar() => setState(() => _abierta = !_abierta);

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final v = widget.vista;
    return MiradorCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            expanded: _abierta,
            onTap: _cambiar,
            label: opcionHablada(v, widget.numero),
            excludeSemantics: true,
            child: InkWell(
              onTap: _cambiar,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 64),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 2,
                              children: [
                                Text(
                                  '${horaCorta(v.inicio)} – '
                                  '${horaCorta(v.llegada)}',
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    fontFeatures: _tabular,
                                    color: ck.textPrimary,
                                  ),
                                ),
                                Text(
                                  '${v.totalMinutos}\u00A0min',
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontFeatures: _tabular,
                                    color: ck.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            _Linea(vista: v),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Icon(
                        _abierta ? CkIcons.chevronUp : CkIcons.chevronDown,
                        color: ck.textSecondary,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          CkAnimatedSize(
            child: _abierta
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${salidaTexto(v)}'
                          '${v.salDesdeTi ? ' ${enMinutos(v, widget.ahora)}' : ''}',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w500,
                            color: ck.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Divider(height: 1, color: context.mirador.hairline),
                        const SizedBox(height: 14),
                        _Pasos(vista: v),
                      ],
                    ),
                  )
                : const SizedBox(width: double.infinity),
          ),
        ],
      ),
    );
  }
}

class _Pasos extends StatelessWidget {
  const _Pasos({required this.vista});

  final OpcionVista vista;

  @override
  Widget build(BuildContext context) {
    final pasos = vista.pasos;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (var i = 0; i < pasos.length; i++)
          _PasoFila(
            key: ValueKey('rutas-paso-${i + 1}'),
            paso: pasos[i],
            numero: i + 1,
            total: pasos.length,
          ),
      ],
    );
  }
}

class _PasoFila extends StatelessWidget {
  const _PasoFila({
    required this.paso,
    required this.numero,
    required this.total,
    super.key,
  });

  final PasoRuta paso;
  final int numero;
  final int total;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final ultimo = numero == total;
    final grande = textoGrande(context);
    final hora = paso.hora == null
        ? null
        : Text(
            horaCorta(paso.hora!),
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              fontFeatures: _tabular,
              color: ck.textPrimary,
            ),
          );
    final texto = Padding(
      padding: EdgeInsets.only(bottom: ultimo ? 4 : 18),
      child: _PasoTexto(paso: paso),
    );
    return Semantics(
      container: true,
      label: pasoHablado(paso, numero, total),
      excludeSemantics: true,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!grande)
              SizedBox(
                width: _timeWidth,
                child: Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: hora,
                ),
              ),
            SizedBox(
              width: _railWidth,
              child: CustomPaint(
                painter: _RailPainter(
                  tipo: paso.tipo,
                  primero: numero == 1,
                  ultimo: ultimo,
                  punteadoAbajo: paso.tipo != PasoTipo.sube,
                  tinta: ck.textPrimary,
                  fondo: context.mirador.soft,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: grande && hora != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [hora, texto],
                    )
                  : texto,
            ),
          ],
        ),
      ),
    );
  }
}

class _PasoTexto extends StatelessWidget {
  const _PasoTexto({required this.paso});

  final PasoRuta paso;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final fuerte = TextStyle(
      fontSize: 16,
      height: 1.35,
      fontWeight: FontWeight.w600,
      color: ck.textPrimary,
    );
    final normal = TextStyle(fontSize: 16, height: 1.35, color: ck.textPrimary);
    final suave = TextStyle(
      fontSize: 15,
      height: 1.35,
      color: ck.textSecondary,
    );
    switch (paso.tipo) {
      case PasoTipo.camina:
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 1),
                child: Icon(
                  CkIcons.directionsWalk,
                  size: 20,
                  color: ck.textSecondary,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(child: Text(caminaTexto(paso), style: normal)),
            ],
          ),
        );
      case PasoTipo.sube:
        final bus = paso.bus!;
        final servicio = servicioTexto(bus);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 4,
              children: [
                RutaPill(bus: bus),
                if (servicio != null && bus.ruta.isNotEmpty)
                  Text(servicio, style: normal),
                if (bus.hacia != null)
                  Text('hacia ${bus.hacia}', style: fuerte),
              ],
            ),
            const SizedBox(height: 4),
            Text(subeDetalle(bus), style: suave),
          ],
        );
      case PasoTipo.baja:
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('Bájate en ${paso.lugar}', style: normal),
        );
      case PasoTipo.llega:
        return Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Text('Llegas a ${paso.lugar}', style: fuerte),
        );
    }
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.tipo,
    required this.primero,
    required this.ultimo,
    required this.punteadoAbajo,
    required this.tinta,
    required this.fondo,
  });

  final PasoTipo tipo;
  final bool primero;
  final bool ultimo;
  final bool punteadoAbajo;
  final Color tinta;
  final Color fondo;

  @override
  void paint(Canvas canvas, Size size) {
    const x = _railWidth / 2;
    final linea = Paint()..color = tinta;
    if (!ultimo) {
      if (punteadoAbajo) {
        for (var y = _nodeY + 9; y < size.height + _nodeY; y += 7) {
          canvas.drawCircle(Offset(x, y), 1.6, linea);
        }
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x - 2, _nodeY, 4, size.height),
            const Radius.circular(2),
          ),
          linea,
        );
      }
    }
    switch (tipo) {
      case PasoTipo.camina:
        canvas.drawCircle(const Offset(x, _nodeY), 6, Paint()..color = fondo);
        canvas.drawCircle(
          const Offset(x, _nodeY),
          5,
          Paint()
            ..color = tinta
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2,
        );
      case PasoTipo.sube || PasoTipo.baja:
        canvas.drawCircle(const Offset(x, _nodeY), 6, linea);
      case PasoTipo.llega:
        final bandera = Path()
          ..moveTo(x, _nodeY + 8)
          ..lineTo(x, _nodeY - 8)
          ..lineTo(x + 12, _nodeY - 4)
          ..lineTo(x, _nodeY);
        canvas.drawPath(
          bandera,
          Paint()
            ..color = tinta
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..strokeJoin = StrokeJoin.round,
        );
        canvas.drawPath(
          Path()
            ..moveTo(x, _nodeY - 8)
            ..lineTo(x + 12, _nodeY - 4)
            ..lineTo(x, _nodeY)
            ..close(),
          linea,
        );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.tipo != tipo ||
      old.primero != primero ||
      old.ultimo != ultimo ||
      old.punteadoAbajo != punteadoAbajo ||
      old.tinta != tinta ||
      old.fondo != fondo;
}
