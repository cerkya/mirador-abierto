import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../compartir/card_sharer.dart';
import '../compartir/mirador_link.dart';
import '../compartir/share_card.dart';
import '../read_aloud/read_aloud_cubit.dart';
import '../settings/municipio.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_tokens.dart';
import 'mercado_copy.dart';
import 'mercado_cubit.dart';
import 'mercado_state.dart';
import 'precio_models.dart';
import 'sipsa_view.dart';
import 'sparkline.dart';

/// The Mercado tab: the Corabastos bulletin in Bogotá, DANE SIPSA prices in
/// any other town.
class MercadoScreen extends StatelessWidget {
  const MercadoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final municipio = context.select<SettingsCubit, Municipio>(
      (c) => c.state.municipio,
    );
    return municipio.codigo == Municipio.bogota.codigo
        ? const _Corabastos()
        : SipsaView(municipio: municipio);
  }
}

class _Corabastos extends StatefulWidget {
  const _Corabastos();

  @override
  State<_Corabastos> createState() => _CorabastosState();
}

class _CorabastosState extends State<_Corabastos> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<MercadoCubit>();
    _controller = TextEditingController(text: cubit.state.query);
    cubit.loadOnce();
  }

  void _readWhenLoaded(BuildContext context, MercadoState state) {
    if (!context.read<SettingsCubit>().state.autoRead) return;
    context.read<ReadAloudCubit>().read(state.spoken);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MercadoCubit>();
    return BlocConsumer<MercadoCubit, MercadoState>(
      listenWhen: (before, now) =>
          before.status == MercadoStatus.loading &&
          now.status != MercadoStatus.loading,
      listener: _readWhenLoaded,
      builder: (context, state) {
        final header = _header(context, state);
        final body = switch (state.status) {
          MercadoStatus.initial || MercadoStatus.loading => _loading(context),
          MercadoStatus.ready => _prices(context, state, cubit),
          MercadoStatus.empty => _message(context, mercadoEmptyMessage, cubit),
          MercadoStatus.offline => _message(
            context,
            mercadoOfflineMessage,
            cubit,
          ),
          MercadoStatus.failure => _message(
            context,
            mercadoFailureMessage,
            cubit,
          ),
        };
        final rows = [...header, ...body];
        return ListView.builder(
          padding: const EdgeInsets.symmetric(
            horizontal: miradorGutter,
            vertical: 16,
          ),
          itemCount: rows.length,
          itemBuilder: (_, i) => rows[i],
        );
      },
    );
  }

  List<Widget> _header(BuildContext context, MercadoState state) {
    final text = Theme.of(context).textTheme;
    return [
      MiradorHeader(
        title: 'Mercado',
        subtitle: state.fechaTexto ?? mercadoTitle,
      ),
      if (state.guardado) ...[
        const SizedBox(height: 8),
        Semantics(
          liveRegion: true,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(CkIcons.cloudOff, color: context.ck.accentWarning),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(mercadoGuardadoMessage, style: text.bodyLarge),
                ),
              ],
            ),
          ),
        ),
      ],
      const SizedBox(height: 16),
    ];
  }

  List<Widget> _loading(BuildContext context) => [
    Semantics(
      liveRegion: true,
      child: Text(
        mercadoLoadingMessage,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
    const SizedBox(height: 16),
    const CkSkeletonGroup(
      child: Column(
        children: [
          CkSkeletonBox(height: 56),
          SizedBox(height: 12),
          CkSkeletonBox(height: 88),
          SizedBox(height: 8),
          CkSkeletonBox(height: 88),
          SizedBox(height: 8),
          CkSkeletonBox(height: 88),
        ],
      ),
    ),
  ];

  List<Widget> _message(
    BuildContext context,
    String message,
    MercadoCubit cubit,
  ) => [
    Semantics(
      liveRegion: true,
      child: Text(message, style: Theme.of(context).textTheme.titleMedium),
    ),
    const SizedBox(height: 16),
    CkButton(
      label: 'Intentar otra vez',
      fullWidth: true,
      onPressed: cubit.load,
    ),
  ];

  List<Widget> _prices(
    BuildContext context,
    MercadoState state,
    MercadoCubit cubit,
  ) {
    final text = Theme.of(context).textTheme;
    final visibles = state.visibles;
    final lectura = state.lectura;
    final rapidos = state.rapidos;
    return [
      CkInput(
        label: 'Buscar un producto',
        placeholder: 'Ej.: papa, tomate, huevo',
        icon: CkIcons.search,
        controller: _controller,
        textInputAction: TextInputAction.search,
        onChanged: cubit.search,
      ),
      if (rapidos.isNotEmpty) ...[
        const SizedBox(height: 16),
        _Rapidos(
          productos: rapidos,
          elegido: state.elegido?.producto,
          onElegir: cubit.seleccionar,
        ),
      ],
      if (lectura != null) ...[
        const SizedBox(height: 20),
        _Lectura(lectura: lectura),
        if (lectura.hayLinea) ...[
          const SizedBox(height: 12),
          PrecioChart(
            valores: lectura.valores,
            indice: lectura.indice,
            onElegir: cubit.elegirSemana,
            descripcion:
                '${lectura.producto}: de ${pesos(lectura.valores.first)} '
                'hace ${lectura.valores.length - 1} semanas a '
                '${pesos(lectura.valores.last)} esta semana',
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(
                child: Text(
                  cuandoSemana(lectura.valores.length - 1),
                  style: _pequeno(context),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  cuandoSemana(0),
                  textAlign: TextAlign.right,
                  style: _pequeno(context),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            'Arrastra el dedo sobre la línea para ver cada semana.',
            style: text.bodyMedium?.copyWith(color: context.ck.textSecondary),
          ),
        ],
      ],
      const SizedBox(height: 20),
      if (visibles.isEmpty)
        Semantics(
          liveRegion: true,
          child: Text(state.noMatchMessage, style: text.titleMedium),
        )
      else
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.mirador.hairline)),
          ),
          child: Column(
            children: [
              for (final p in visibles)
                _PrecioRow(
                  precio: p,
                  fecha: state.boletin!.fecha,
                  onElegir: () => cubit.seleccionar(p.producto),
                ),
            ],
          ),
        ),
      const SizedBox(height: 12),
      Text(mercadoNota, style: _pequeno(context)),
    ];
  }
}

TextStyle _pequeno(BuildContext context) =>
    TextStyle(fontSize: 13, height: 1.45, color: context.ck.textMuted);

class _Rapidos extends StatelessWidget {
  const _Rapidos({
    required this.productos,
    required this.elegido,
    required this.onElegir,
  });

  final List<Precio> productos;
  final String? elegido;
  final ValueChanged<String> onElegir;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final p in productos) ...[
            Semantics(
              button: true,
              selected: p.producto == elegido,
              label: nombreProducto(p.producto),
              onTap: () => onElegir(p.producto),
              excludeSemantics: true,
              child: GestureDetector(
                key: ValueKey('chip-${p.producto}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onElegir(p.producto),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 44),
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(
                      MiradorTokens.pillRadius,
                    ),
                    color: p.producto == elegido
                        ? tokens.chosen
                        : context.ck.surface,
                    border: Border.all(
                      color: p.producto == elegido
                          ? tokens.chosen
                          : tokens.hairline,
                    ),
                  ),
                  child: Text(
                    nombreProducto(p.producto),
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: p.producto == elegido
                          ? tokens.onChosen
                          : context.ck.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
    );
  }
}

class _Lectura extends StatelessWidget {
  const _Lectura({required this.lectura});

  final LecturaPrecio lectura;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final ck = context.ck;
    final deltaColor = switch (lectura.variacion) {
      Variacion.sube => tokens.statusRed,
      Variacion.baja => tokens.statusGreen,
      _ => ck.textSecondary,
    };
    return Semantics(
      liveRegion: true,
      container: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${lectura.producto} · ${lectura.cuando}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: ck.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(
                    lectura.cifra,
                    key: const ValueKey('precio-grande'),
                    style: TextStyle(
                      fontSize: 64,
                      height: 1,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -64 * 0.045,
                      color: ck.textPrimary,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                lectura.unidad,
                style: TextStyle(fontSize: 18, color: ck.textSecondary),
              ),
            ],
          ),
          if (lectura.delta.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              lectura.delta,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: deltaColor,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _PrecioRow extends StatelessWidget {
  const _PrecioRow({
    required this.precio,
    required this.fecha,
    required this.onElegir,
  });

  final Precio precio;
  final DateTime fecha;
  final VoidCallback onElegir;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ck = context.ck;
    final nombre = nombreProducto(precio.producto);
    final variacion = variacionTexto(precio.cambio);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.mirador.hairline)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: Row(
          children: [
            Expanded(
              child: InkWell(
                onTap: onElegir,
                child: MergeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                nombre,
                                style: text.titleMedium?.copyWith(
                                  color: ck.textPrimary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                precioTexto(precio),
                                style: text.bodyMedium?.copyWith(
                                  color: ck.textMuted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        _VariacionTag(variacion: precio.cambio),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Compartir el precio de $nombre',
              icon: const Icon(CkIcons.share),
              color: context.mirador.link,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () => showShareCard(
                context,
                ShareCardData(
                  titulo: nombre,
                  lineas: [precioTexto(precio), variacion],
                  fuente: fuenteBoletin(fecha),
                  enlace: PreciosLink(fecha).uri,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VariacionTag extends StatelessWidget {
  const _VariacionTag({required this.variacion});

  final Variacion? variacion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final (glyph, label, color) = switch (variacion) {
      Variacion.sube => ('▲', 'Subió', tokens.statusRed),
      Variacion.baja => ('▼', 'Bajó', tokens.statusGreen),
      Variacion.estable => ('=', 'Igual', context.ck.textSecondary),
      null => ('', '', context.ck.textSecondary),
    };
    if (variacion == null) return const SizedBox.shrink();
    return Text(
      '$glyph $label',
      style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600, color: color),
    );
  }
}
