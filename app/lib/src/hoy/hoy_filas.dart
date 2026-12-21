import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../avisos/avisos.dart';
import '../mercado/mercado_copy.dart';
import '../mercado/mercado_cubit.dart';
import '../mercado/mercado_state.dart';
import '../mercado/precio_models.dart';
import '../mercado/sipsa_copy.dart';
import '../mercado/sipsa_cubit.dart';
import '../mercado/sipsa_models.dart';
import '../mercado/sipsa_state.dart';
import '../quejas/dias_habiles.dart';
import '../quejas/mis_quejas_cubit.dart';
import '../settings/municipio.dart';
import '../settings/settings_cubit.dart';
import '../tullave/tullave_copy.dart';
import '../tullave/tullave_screen.dart';
import '../ui/mirador_tokens.dart';
import 'hoy_widgets.dart';

/// Today's market price on Hoy: the Corabastos bulletin in Bogotá, the DANE
/// SIPSA price of the chosen town's market, or the nearest one, elsewhere.
class MercadoFila extends StatelessWidget {
  const MercadoFila({super.key});

  @override
  Widget build(BuildContext context) {
    final municipio = context.select<SettingsCubit, Municipio>(
      (c) => c.state.municipio,
    );
    return municipio.codigo == Municipio.bogota.codigo
        ? const _CorabastosFila()
        : _SipsaFila(municipio: municipio);
  }
}

class _CorabastosFila extends StatelessWidget {
  const _CorabastosFila();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MercadoCubit>();
    return BlocBuilder<MercadoCubit, MercadoState>(
      builder: (context, state) {
        final tokens = context.mirador;
        return switch (state.status) {
          MercadoStatus.empty => const SizedBox.shrink(),
          MercadoStatus.initial || MercadoStatus.loading => const HoyFila(
            key: ValueKey('hoy-mercado'),
            titulo: 'Mercado',
            detalle: mercadoLoadingMessage,
          ),
          MercadoStatus.offline || MercadoStatus.failure => HoyFila(
            key: const ValueKey('hoy-mercado'),
            titulo: 'Mercado',
            detalle: state.status == MercadoStatus.offline
                ? mercadoOfflineMessage
                : mercadoFailureMessage,
            trailing: HoyValor('Intentar otra vez', color: tokens.link),
            onTap: cubit.load,
          ),
          MercadoStatus.ready => _precio(context, state),
        };
      },
    );
  }

  Widget _precio(BuildContext context, MercadoState state) {
    final items = [
      for (final p in state.boletin?.items ?? const <Precio>[])
        if (precioTexto(p).isNotEmpty) p,
    ];
    if (items.isEmpty) return const SizedBox.shrink();
    final p = items.firstWhere(
      (p) => p.variacion == Variacion.sube || p.variacion == Variacion.baja,
      orElse: () => items.first,
    );
    final tokens = context.mirador;
    final (etiqueta, tono) = switch (p.variacion) {
      Variacion.sube => ('▲ Subió', tokens.statusRed),
      Variacion.baja => ('▼ Bajó', tokens.statusGreen),
      Variacion.estable || null => ('= Igual', context.ck.textSecondary),
    };
    return HoyFila(
      key: const ValueKey('hoy-mercado'),
      titulo: nombreProducto(p.producto),
      detalle: precioTexto(p),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (p.historia.length >= 2) ...[
            _Tendencia(puntos: [for (final h in p.historia) h.libraPrimera]),
            const SizedBox(width: 8),
          ],
          Flexible(child: HoyValor(etiqueta, color: tono)),
        ],
      ),
    );
  }
}

class _SipsaFila extends StatefulWidget {
  const _SipsaFila({required this.municipio});

  final Municipio municipio;

  @override
  State<_SipsaFila> createState() => _SipsaFilaState();
}

class _SipsaFilaState extends State<_SipsaFila> {
  @override
  void initState() {
    super.initState();
    context.read<SipsaCubit>().elegir(widget.municipio);
  }

  @override
  void didUpdateWidget(_SipsaFila oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.municipio != widget.municipio) {
      context.read<SipsaCubit>().elegir(widget.municipio);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SipsaCubit>();
    return BlocBuilder<SipsaCubit, SipsaState>(
      builder: (context, state) {
        if (state.municipio != widget.municipio) {
          return const HoyFila(
            key: ValueKey('hoy-mercado'),
            titulo: 'Mercado',
            detalle: mercadoLoadingMessage,
          );
        }
        return switch (state.status) {
          SipsaStatus.empty => const SizedBox.shrink(),
          SipsaStatus.initial || SipsaStatus.loading => const HoyFila(
            key: ValueKey('hoy-mercado'),
            titulo: 'Mercado',
            detalle: mercadoLoadingMessage,
          ),
          SipsaStatus.offline || SipsaStatus.failure => HoyFila(
            key: const ValueKey('hoy-mercado'),
            titulo: 'Mercado',
            detalle: state.status == SipsaStatus.offline
                ? mercadoOfflineMessage
                : mercadoFailureMessage,
            trailing: HoyValor(sipsaReintentar, color: context.mirador.link),
            onTap: cubit.load,
          ),
          SipsaStatus.ready => _precio(state),
        };
      },
    );
  }

  Widget _precio(SipsaState state) {
    final items = [
      for (final plaza in state.precios?.mercados ?? const <PlazaSipsa>[])
        ...plaza.items,
    ];
    final mercado = state.mercado ?? state.municipio;
    if (items.isEmpty || mercado == null) return const SizedBox.shrink();
    final p = items.first;
    return HoyFila(
      key: const ValueKey('hoy-mercado'),
      titulo: p.articulo,
      detalle: sipsaHoy(p, mercado.consulta),
    );
  }
}

class _Tendencia extends StatelessWidget {
  const _Tendencia({required this.puntos});

  final List<num> puntos;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        size: const Size(56, 22),
        painter: _TendenciaPainter(puntos, context.ck.textPrimary),
      ),
    );
  }
}

class _TendenciaPainter extends CustomPainter {
  const _TendenciaPainter(this.puntos, this.color);

  final List<num> puntos;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final minimo = puntos.reduce((a, b) => a < b ? a : b).toDouble();
    final maximo = puntos.reduce((a, b) => a > b ? a : b).toDouble();
    final rango = maximo - minimo;
    final camino = Path();
    for (var i = 0; i < puntos.length; i++) {
      final x = size.width * i / (puntos.length - 1);
      final y = rango == 0
          ? size.height / 2
          : size.height - (puntos[i] - minimo) / rango * (size.height - 4) - 2;
      if (i == 0) {
        camino.moveTo(x, y);
      } else {
        camino.lineTo(x, y);
      }
    }
    canvas.drawPath(
      camino,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_TendenciaPainter old) =>
      old.puntos != puntos || old.color != color;
}

class QuejaFila extends StatelessWidget {
  const QuejaFila({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<MisQuejasCubit>().state;
    if (state.items.isEmpty) return const SizedBox.shrink();
    final q = state.items.first;
    final aviso = quejaAviso(q, state.hoy);
    final hoy = DateTime(state.hoy.year, state.hoy.month, state.hoy.day);
    final pendiente = q.plazo.isAfter(hoy);
    final fecha = fechaEnPalabras(
      q.plazo,
    ).replaceFirst(' de ${q.plazo.year}', '');
    return HoyFila(
      key: const ValueKey('hoy-queja'),
      titulo: 'Tu queja a ${q.destino}',
      detalle: pendiente ? 'Debe responderte el $fecha' : aviso.detalle,
      trailing: aviso.cuando == null
          ? null
          : HoyValor(
              aviso.cuando!,
              color: aviso.vencido ? context.mirador.statusRed : null,
            ),
    );
  }
}

/// The Hoy row that opens how to recharge TuLlave, for people on the bus.
class TuLlaveFila extends StatelessWidget {
  const TuLlaveFila({super.key});

  @override
  Widget build(BuildContext context) {
    return HoyFila(
      key: const ValueKey('hoy-tullave'),
      titulo: tullaveTitulo,
      detalle: tullaveFilaDetalle,
      trailing: HoyValor(tullaveFilaVer, color: context.mirador.link),
      onTap: () => abrirTuLlave(context),
    );
  }
}
