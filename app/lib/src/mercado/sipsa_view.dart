import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../read_aloud/read_aloud_cubit.dart';
import '../settings/municipio.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_tokens.dart';
import 'mercado_copy.dart';
import 'sipsa_copy.dart';
import 'sipsa_cubit.dart';
import 'sipsa_models.dart';
import 'sipsa_state.dart';

/// Mercado for a town other than Bogotá: DANE SIPSA prices per kilo.
class SipsaView extends StatefulWidget {
  const SipsaView({required this.municipio, super.key});

  final Municipio municipio;

  @override
  State<SipsaView> createState() => _SipsaViewState();
}

class _SipsaViewState extends State<SipsaView> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    final cubit = context.read<SipsaCubit>();
    _controller = TextEditingController(text: cubit.state.query);
    cubit.elegir(widget.municipio);
  }

  @override
  void didUpdateWidget(SipsaView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.municipio != widget.municipio) {
      context.read<SipsaCubit>().elegir(widget.municipio);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _readWhenLoaded(BuildContext context, SipsaState state) {
    if (!context.read<SettingsCubit>().state.autoRead) return;
    context.read<ReadAloudCubit>().read(state.spoken);
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<SipsaCubit>();
    return BlocConsumer<SipsaCubit, SipsaState>(
      listenWhen: (before, now) =>
          before.status == SipsaStatus.loading &&
          now.status != SipsaStatus.loading,
      listener: _readWhenLoaded,
      builder: (context, state) {
        final body = switch (state.status) {
          SipsaStatus.initial || SipsaStatus.loading => _loading(context),
          SipsaStatus.ready => _prices(context, state, cubit),
          SipsaStatus.empty ||
          SipsaStatus.offline ||
          SipsaStatus.failure => _message(context, state.mensaje, cubit),
        };
        final rows = [..._header(context, state), ...body];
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

  List<Widget> _header(BuildContext context, SipsaState state) {
    final text = Theme.of(context).textTheme;
    return [
      MiradorHeader(
        title: sipsaEncabezado,
        subtitle: state.titulo ?? sipsaTitulo(widget.municipio.consulta),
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
      if (state.cercanoTexto != null) ...[
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(state.cercanoTexto!, style: text.bodyLarge),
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
          CkSkeletonBox(height: 72),
          SizedBox(height: 8),
          CkSkeletonBox(height: 72),
          SizedBox(height: 8),
          CkSkeletonBox(height: 72),
        ],
      ),
    ),
  ];

  List<Widget> _message(
    BuildContext context,
    String message,
    SipsaCubit cubit,
  ) => [
    Semantics(
      liveRegion: true,
      child: Text(message, style: Theme.of(context).textTheme.titleMedium),
    ),
    const SizedBox(height: 16),
    CkButton(label: sipsaReintentar, fullWidth: true, onPressed: cubit.load),
  ];

  List<Widget> _prices(
    BuildContext context,
    SipsaState state,
    SipsaCubit cubit,
  ) {
    final text = Theme.of(context).textTheme;
    final plazas = state.plazas;
    final nada = plazas.every((p) => p.items.isEmpty);
    return [
      CkInput(
        label: sipsaBuscar,
        placeholder: sipsaBuscarEjemplo,
        icon: CkIcons.search,
        controller: _controller,
        textInputAction: TextInputAction.search,
        onChanged: cubit.search,
      ),
      if (nada) ...[
        const SizedBox(height: 20),
        Semantics(
          liveRegion: true,
          child: Text(
            sipsaSinCoincidencia(state.query),
            style: text.titleMedium,
          ),
        ),
      ],
      for (final plaza in plazas) ..._plaza(context, plaza, mostrarVacia: nada),
      const SizedBox(height: 12),
      Text(sipsaNota, style: _pequeno(context)),
    ];
  }

  List<Widget> _plaza(
    BuildContext context,
    PlazaSipsa plaza, {
    required bool mostrarVacia,
  }) {
    if (plaza.items.isEmpty && !mostrarVacia) return const [];
    final text = Theme.of(context).textTheme;
    return [
      const SizedBox(height: 20),
      Semantics(
        header: true,
        child: Text(
          plaza.fuente,
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
        ),
      ),
      const SizedBox(height: 4),
      Text(sipsaFuente(plaza), style: _pequeno(context)),
      if (plaza.items.isNotEmpty) ...[
        const SizedBox(height: 8),
        DecoratedBox(
          decoration: BoxDecoration(
            border: Border(top: BorderSide(color: context.mirador.hairline)),
          ),
          child: Column(
            children: [for (final p in plaza.items) _ProductoRow(producto: p)],
          ),
        ),
      ],
    ];
  }
}

TextStyle _pequeno(BuildContext context) =>
    TextStyle(fontSize: 13, height: 1.45, color: context.ck.textMuted);

class _ProductoRow extends StatelessWidget {
  const _ProductoRow({required this.producto});

  final ProductoSipsa producto;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ck = context.ck;
    final rango = sipsaRango(producto);
    final cifras = text.bodyMedium?.copyWith(
      color: ck.textMuted,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.mirador.hairline)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 60),
        child: MergeSemantics(
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  producto.articulo,
                  style: text.titleMedium?.copyWith(
                    color: ck.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sipsaPromedio(producto),
                  style: text.bodyLarge?.copyWith(
                    color: ck.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (rango != null) Text(rango, style: cifras),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
