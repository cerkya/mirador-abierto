import 'package:core_ui/core_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_map/flutter_map.dart';

import '../rutas/donde_vas.dart';
import '../rutas/rutas_copy.dart';
import '../rutas/rutas_cubit.dart';
import '../rutas/rutas_state.dart';
import '../ui/horario_tag.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_tokens.dart';
import 'buses_map.dart';
import 'novedades_block.dart';
import 'paradero.dart';
import 'paraderos_cubit.dart';
import 'paraderos_map.dart';
import 'paraderos_state.dart';
import 'proximo_bus.dart';
import 'salidas_aviso.dart';
import 'salidas_models.dart';
import 'tictac.dart';
import 'tipo_pill.dart';

class ParaderosScreen extends StatefulWidget {
  const ParaderosScreen({this.tileProvider, super.key});

  final TileProvider? tileProvider;

  @override
  State<ParaderosScreen> createState() => _ParaderosScreenState();
}

class _ParaderosScreenState extends State<ParaderosScreen>
    with WidgetsBindingObserver {
  final _controller = TextEditingController();
  late final ParaderosCubit _paraderos;
  ValueListenable<TickerModeData>? _enPantalla;
  var _primerPlano = true;

  @override
  void initState() {
    super.initState();
    _paraderos = context.read<ParaderosCubit>()..start();
    context.read<RutasCubit>().prepare();
    _primerPlano = _enPrimerPlano(WidgetsBinding.instance.lifecycleState);
    WidgetsBinding.instance.addObserver(this);
  }

  static bool _enPrimerPlano(AppLifecycleState? ciclo) =>
      ciclo != AppLifecycleState.hidden &&
      ciclo != AppLifecycleState.paused &&
      ciclo != AppLifecycleState.detached;

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _primerPlano = _enPrimerPlano(state);
    _enVivo();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enPantalla = TickerMode.getValuesNotifier(context);
    if (enPantalla != _enPantalla) {
      _enPantalla?.removeListener(_enVivo);
      _enPantalla = enPantalla..addListener(_enVivo);
    }
    _enVivo();
  }

  void _enVivo() {
    if (_primerPlano && (_enPantalla?.value.enabled ?? true)) {
      _paraderos.verEnVivo();
    } else {
      _paraderos.pausarEnVivo();
    }
  }

  @override
  void dispose() {
    _enPantalla?.removeListener(_enVivo);
    WidgetsBinding.instance.removeObserver(this);
    _paraderos.pausarEnVivo();
    _controller.dispose();
    super.dispose();
  }

  void _search() =>
      context.read<ParaderosCubit>().searchPlace(_controller.text);

  void _again() {
    _controller.clear();
    context.read<ParaderosCubit>().reset();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<ParaderosCubit>();
    return Tictac(
      onTick: cubit.refrescarSalidas,
      onResume: () => cubit.refrescarSalidas(alVolver: true),
      builder: (context) => BlocBuilder<ParaderosCubit, ParaderosState>(
        builder: (context, state) => ListView(
          key: const ValueKey('screen-moverme'),
          padding: const EdgeInsets.symmetric(
            horizontal: miradorGutter,
            vertical: 16,
          ),
          children: [
            const MiradorHeader(title: 'Moverme', subtitle: paraderosTitle),
            const SizedBox(height: 12),
            BlocBuilder<RutasCubit, RutasState>(
              buildWhen: (a, b) =>
                  a.disponible != b.disponible || a.recientes != b.recientes,
              builder: (context, rutas) => rutas.disponible
                  ? Padding(
                      key: const ValueKey('moverme-donde-vas'),
                      padding: const EdgeInsets.only(bottom: 16),
                      child: _askCard(context, [
                        DondeVasContenido(recientes: rutas.recientes),
                      ], title: dondeVas),
                    )
                  : const SizedBox.shrink(),
            ),
            ...switch (state.status) {
              ParaderosStatus.idle => _idle(context, cubit),
              ParaderosStatus.loading => _loading(context),
              ParaderosStatus.offline => _message(
                context,
                paraderosOfflineMessage,
                'Intentar otra vez',
                cubit.retry,
              ),
              ParaderosStatus.failure => _message(
                context,
                paraderosFailureMessage,
                'Intentar otra vez',
                cubit.retry,
              ),
              ParaderosStatus.locating => _locating(context),
              ParaderosStatus.results => _results(context, state, cubit),
              ParaderosStatus.typing => _typing(context, state, cubit),
              ParaderosStatus.matches => _matches(context, state, cubit),
              ParaderosStatus.noMatch => _message(
                context,
                noMatchMessage(state.query),
                'Buscar otra vez',
                cubit.chooseTyping,
              ),
              ParaderosStatus.outOfCoverage => _outOfCoverage(context, cubit),
            },
            const SizedBox(height: 16),
            const _Source(),
          ],
        ),
      ),
    );
  }

  Widget _note(BuildContext context, String text, {IconData? icon}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon ?? Icons.info_outline, color: context.ck.accentBlue),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.bodyLarge),
        ),
      ],
    );
  }

  Widget _askCard(
    BuildContext context,
    List<Widget> children, {
    String title = paraderosWhereFrom,
  }) {
    return MiradorCard(
      radius: 28,
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: TextStyle(
                fontSize: 25,
                fontWeight: FontWeight.w600,
                letterSpacing: -0.6,
                color: context.ck.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...children,
        ],
      ),
    );
  }

  List<Widget> _idle(BuildContext context, ParaderosCubit cubit) => [
    _askCard(context, [
      _note(context, paraderosAsk, icon: CkIcons.location),
      const SizedBox(height: 16),
      CkButton(
        label: usarMiUbicacion,
        icon: CkIcons.myLocation,
        fullWidth: true,
        onPressed: cubit.useMyLocation,
      ),
      const SizedBox(height: 12),
      CkButton(
        label: 'Escribir una estación',
        variant: CkButtonVariant.secondary,
        icon: CkIcons.search,
        fullWidth: true,
        onPressed: cubit.chooseTyping,
      ),
    ]),
  ];

  List<Widget> _loading(BuildContext context) => [
    Semantics(
      liveRegion: true,
      child: Text(
        paraderosLoadingMessage,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
    const SizedBox(height: 16),
    const CkSkeletonGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CkSkeletonBox(height: 72),
          SizedBox(height: 12),
          CkSkeletonBox(height: 72),
          SizedBox(height: 12),
          CkSkeletonBox(height: 72),
        ],
      ),
    ),
  ];

  List<Widget> _locating(BuildContext context) => [
    Semantics(
      liveRegion: true,
      child: Text(
        paraderosLocatingMessage,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
  ];

  List<Widget> _message(
    BuildContext context,
    String message,
    String action,
    VoidCallback onPressed,
  ) => [
    Semantics(
      liveRegion: true,
      child: Text(message, style: Theme.of(context).textTheme.titleMedium),
    ),
    const SizedBox(height: 16),
    CkButton(label: action, fullWidth: true, onPressed: onPressed),
  ];

  List<Widget> _outOfCoverage(BuildContext context, ParaderosCubit cubit) => [
    Semantics(
      liveRegion: true,
      child: Text(
        paraderosOutOfCoverageMessage,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
    const SizedBox(height: 16),
    CkButton(
      label: 'Escribir una estación',
      fullWidth: true,
      onPressed: cubit.chooseTyping,
    ),
  ];

  List<Widget> _results(
    BuildContext context,
    ParaderosState state,
    ParaderosCubit cubit,
  ) {
    final origin = state.origin;
    final ahora = cubit.now();
    final proximos = proximosBuses(state.results, state.salidas, ahora);
    final enVivo = state.proximoEnVivo;
    final aviso = state.salidasStatus;
    final abierto = state.busesCerca;
    return [
      if (proximos.isNotEmpty || enVivo != null) ...[
        ProximoBusPanel(
          buses: proximos,
          ahora: ahora,
          enVivo: enVivo,
          onVerDondeVa: cubit.buses == null ? null : cubit.verBuses,
          mapa: abierto == null || enVivo == null
              ? null
              : BusesMapa(
                  parada: state.results.first.paradero,
                  buses: abierto,
                  tileProvider: widget.tileProvider,
                ),
          onOcultarMapa: cubit.ocultarBuses,
        ),
        const SizedBox(height: 16),
      ] else if (aviso != null && aviso != SalidasStatus.ready) ...[
        SalidasAviso(status: aviso, onRetry: cubit.retrySalidas),
        const SizedBox(height: 16),
      ],
      if (abierto != null && enVivo == null) ...[
        BusesMapa(
          parada: state.results.first.paradero,
          buses: abierto,
          onOcultar: cubit.ocultarBuses,
          tileProvider: widget.tileProvider,
        ),
        const SizedBox(height: 16),
      ],
      if (state.novedadesCerca.isNotEmpty) ...[
        NovedadesBlock(novedades: state.novedadesCerca),
        const SizedBox(height: 16),
      ],
      if (origin != null) ...[
        ParaderosMap(
          origin: origin,
          stops: [for (final cerca in state.results) cerca.paradero],
          originLabel: state.originLabel,
          tileProvider: widget.tileProvider,
        ),
        const SizedBox(height: 12),
      ],
      _askCard(context, [
        CkButton(
          label: 'Escribir una estación',
          icon: CkIcons.search,
          fullWidth: true,
          onPressed: cubit.chooseTyping,
        ),
        const SizedBox(height: 12),
        CkButton(
          label: usarMiUbicacion,
          variant: CkButtonVariant.secondary,
          icon: CkIcons.myLocation,
          fullWidth: true,
          onPressed: cubit.useMyLocation,
        ),
      ]),
      const SizedBox(height: 16),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Semantics(
          liveRegion: true,
          header: true,
          child: Text(
            state.resultsHeading,
            style: TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w600,
              color: context.ck.textPrimary,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      MiradorCard(
        child: Column(
          children: [
            for (var i = 0; i < state.results.length; i++) ...[
              if (i > 0)
                Divider(height: 1, indent: 16, color: context.mirador.hairline),
              _StopRow(
                cerca: state.results[i],
                rutas: _rutasDe(state.results[i], state, ahora),
                sinBuses: _sinBuses(state.results[i], state),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 12),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Text(
          paraderosStraightLine,
          style: Theme.of(
            context,
          ).textTheme.bodyMedium?.copyWith(color: context.ck.textSecondary),
        ),
      ),
    ];
  }

  List<RutaSalidas> _rutasDe(
    ParaderoCerca cerca,
    ParaderosState state,
    DateTime ahora,
  ) {
    final parada = state.salidas[cerca.paradero.id];
    if (parada == null || parada.status != SalidasStatus.ready) return const [];
    return alcanzables(parada.rutas, ahora, cerca.minutosCaminando);
  }

  bool _sinBuses(ParaderoCerca cerca, ParaderosState state) {
    final parada = state.salidas[cerca.paradero.id];
    return parada != null &&
        parada.status == SalidasStatus.ready &&
        parada.rutas.isEmpty;
  }

  List<Widget> _typing(
    BuildContext context,
    ParaderosState state,
    ParaderosCubit cubit,
  ) {
    final why = state.why ?? TypingWhy.chosen;
    return [
      _askCard(context, [
        Semantics(liveRegion: true, child: _note(context, typingMessage(why))),
        const SizedBox(height: 16),
        CkInput(
          label: 'Nombre de la estación',
          placeholder: 'Ej.: Portal Norte o Calle 72',
          controller: _controller,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
        ),
        const SizedBox(height: 16),
        ValueListenableBuilder<TextEditingValue>(
          valueListenable: _controller,
          builder: (context, value, _) => CkButton(
            label: 'Buscar paraderos',
            fullWidth: true,
            onPressed: value.text.trim().isEmpty ? null : _search,
          ),
        ),
        const SizedBox(height: 12),
        if (why == TypingWhy.deniedForever)
          CkButton(
            label: 'Abrir ajustes',
            variant: CkButtonVariant.secondary,
            icon: Icons.settings_outlined,
            fullWidth: true,
            onPressed: cubit.openSettings,
          )
        else
          CkButton(
            label: usarMiUbicacion,
            variant: CkButtonVariant.secondary,
            icon: CkIcons.myLocation,
            fullWidth: true,
            onPressed: cubit.useMyLocation,
          ),
      ]),
    ];
  }

  List<Widget> _matches(
    BuildContext context,
    ParaderosState state,
    ParaderosCubit cubit,
  ) => [
    Semantics(
      header: true,
      child: Text(
        paraderosMatchesTitle,
        style: Theme.of(context).textTheme.headlineSmall,
      ),
    ),
    const SizedBox(height: 12),
    for (final station in state.matches) ...[
      _StationRow(station: station, onTap: () => cubit.pickStation(station)),
      const SizedBox(height: 8),
    ],
    Align(
      alignment: Alignment.centerLeft,
      child: TextButton(
        style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
        onPressed: () {
          _again();
          cubit.chooseTyping();
        },
        child: const Text('Escribir otro nombre'),
      ),
    ),
  ];
}

class _StopRow extends StatelessWidget {
  const _StopRow({
    required this.cerca,
    this.rutas = const [],
    this.sinBuses = false,
  });

  final ParaderoCerca cerca;
  final List<RutaSalidas> rutas;
  final bool sinBuses;

  @override
  Widget build(BuildContext context) {
    final p = cerca.paradero;
    final ck = context.ck;
    final detail = '${cerca.minutosCaminando} min a pie · ${cerca.distancia}';
    final salidas = [
      for (final r in rutas)
        '${r.ruta} hacia ${r.hacia}, ${r.salidas.map(horaCorta).join(', ')}',
    ];
    return Semantics(
      label:
          '${p.nombre}, ${p.tipo.spoken}, $detail'
          '${salidas.isEmpty ? '' : '. Horarios: ${salidas.join('. ')}'}'
          '${sinBuses ? '. $paraderosSinBuses' : ''}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: Row(
            children: [
              TipoPill(tipo: p.tipo),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.nombre,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w500,
                        color: ck.textPrimary,
                      ),
                    ),
                    Text(
                      detail,
                      style: TextStyle(fontSize: 15, color: ck.textSecondary),
                    ),
                    if (sinBuses) ...[
                      const SizedBox(height: 4),
                      Text(
                        paraderosSinBuses,
                        style: TextStyle(fontSize: 15, color: ck.textSecondary),
                      ),
                    ],
                    if (rutas.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      const HorarioTag(onCard: true),
                      for (final r in rutas) _SalidasRuta(ruta: r),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SalidasRuta extends StatelessWidget {
  const _SalidasRuta({required this.ruta});

  final RutaSalidas ruta;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${ruta.ruta} hacia ${ruta.hacia}',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: ck.textPrimary,
            ),
          ),
          Text(
            ruta.salidas.map(horaCorta).join(' · '),
            style: TextStyle(fontSize: 15, color: ck.textPrimary),
          ),
        ],
      ),
    );
  }
}

class _StationRow extends StatelessWidget {
  const _StationRow({required this.station, required this.onTap});

  final Paradero station;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final address = station.direccion;
    return Semantics(
      button: true,
      label: address == null ? station.nombre : '${station.nombre}, $address',
      onTap: onTap,
      excludeSemantics: true,
      child: CkCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      station.nombre,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (address != null)
                      Text(
                        address,
                        style: text.bodyMedium?.copyWith(
                          color: context.ck.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: context.ck.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _Source extends StatelessWidget {
  const _Source();

  @override
  Widget build(BuildContext context) {
    return Text(
      paraderosSource,
      style: Theme.of(
        context,
      ).textTheme.bodySmall?.copyWith(color: context.ck.textSecondary),
    );
  }
}
