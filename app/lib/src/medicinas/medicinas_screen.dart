import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../analitica/te_sirvio.dart';
import '../revisar/mirador_verdict_card.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'aviso_medico.dart';
import 'medicina_copy.dart';
import 'medicina_models.dart';
import 'medicinas_cubit.dart';
import 'medicinas_state.dart';
import 'recordatorios_widgets.dart';

class MedicinasScreen extends StatefulWidget {
  const MedicinasScreen({super.key});

  @override
  State<MedicinasScreen> createState() => _MedicinasScreenState();
}

class _MedicinasScreenState extends State<MedicinasScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    context.read<MedicinasCubit>().ensureLoaded();
  }

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _search() => context.read<MedicinasCubit>().search(_controller.text);

  void _another() {
    _controller.clear();
    context.read<MedicinasCubit>().reset();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<MedicinasCubit>();
    return BlocConsumer<MedicinasCubit, MedicinasState>(
      listenWhen: (before, now) => before.status != now.status,
      listener: (context, state) {
        if (_scroll.hasClients) _scroll.jumpTo(0);
      },
      builder: (context, state) => ListView(
        controller: _scroll,
        padding: const EdgeInsets.all(16),
        children: switch (state.status) {
          MedicinasStatus.form => _form(context, state, cubit),
          MedicinasStatus.reading => _reading(context),
          MedicinasStatus.idle || MedicinasStatus.loading => _loading(context),
          MedicinasStatus.offline => _message(
            context,
            medicinasOfflineMessage,
            'Intentar otra vez',
            cubit.retry,
          ),
          MedicinasStatus.failure => _message(
            context,
            medicinasFailureMessage,
            'Intentar otra vez',
            cubit.retry,
          ),
          MedicinasStatus.results => _results(context, state, cubit),
          MedicinasStatus.verdict => _verdict(context, state),
          MedicinasStatus.noResult => _notFound(context, state),
        },
      ),
    );
  }

  List<Widget> _form(
    BuildContext context,
    MedicinasState state,
    MedicinasCubit cubit,
  ) {
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        header: true,
        child: Text(medicinasTitle, style: text.headlineMedium),
      ),
      const SizedBox(height: 12),
      const TusRecordatorios(),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CkIcons.info, color: context.mirador.link),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Escribe el nombre, el ingrediente o el número de registro. '
              'La búsqueda se hace en tu celular.',
              style: text.bodyLarge,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      CkButton(
        label: 'Escanear la caja',
        icon: CkIcons.camera,
        variant: CkButtonVariant.secondary,
        fullWidth: true,
        onPressed: cubit.escanear,
      ),
      const SizedBox(height: 8),
      Text(
        'Toma una foto de donde dice INVIMA. La foto se lee en tu celular '
        'y se borra enseguida.',
        style: text.bodyMedium,
      ),
      if (state.aviso case final aviso?) ...[
        const SizedBox(height: 16),
        Semantics(liveRegion: true, child: Text(aviso, style: text.bodyLarge)),
      ],
      const SizedBox(height: 16),
      CkInput(
        label: 'Nombre o registro sanitario',
        placeholder: 'Ej.: Losartán o 2019M-0012345-R1',
        helper: 'El registro puede llevar espacios, puntos y guiones.',
        controller: _controller,
        textInputAction: TextInputAction.search,
        onSubmitted: (_) => _search(),
      ),
      const SizedBox(height: 16),
      ValueListenableBuilder<TextEditingValue>(
        valueListenable: _controller,
        builder: (context, value, _) => CkButton(
          label: 'Revisar',
          fullWidth: true,
          onPressed: value.text.trim().isEmpty ? null : _search,
        ),
      ),
    ];
  }

  List<Widget> _reading(BuildContext context) => [
    Semantics(
      liveRegion: true,
      child: Text(
        medicinasReadingMessage,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
    const SizedBox(height: 16),
    const CkSkeletonGroup(child: CkSkeletonBox(height: 96)),
  ];

  List<Widget> _loading(BuildContext context) => [
    Semantics(
      liveRegion: true,
      child: Text(
        medicinasLoadingMessage,
        style: Theme.of(context).textTheme.titleMedium,
      ),
    ),
    const SizedBox(height: 16),
    const CkSkeletonGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CkSkeletonBox(height: 28, width: 240),
          SizedBox(height: 12),
          CkSkeletonBox(height: 96),
          SizedBox(height: 12),
          CkSkeletonBox(height: 160),
        ],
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

  List<Widget> _results(
    BuildContext context,
    MedicinasState state,
    MedicinasCubit cubit,
  ) {
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        header: true,
        child: Text(medicinasResultsTitle, style: text.headlineSmall),
      ),
      if (state.total > state.results.length) ...[
        const SizedBox(height: 8),
        Text(
          'Encontramos ${state.total}. Te mostramos ${state.results.length}: '
          'escribe más del nombre para afinar.',
          style: text.bodyLarge,
        ),
      ],
      const SizedBox(height: 12),
      for (final medicina in state.results) ...[
        _CandidateRow(medicina: medicina, onTap: () => cubit.pick(medicina)),
        const SizedBox(height: 8),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: _another,
          child: const Text('Escribir otro nombre'),
        ),
      ),
    ];
  }

  List<Widget> _notFound(BuildContext context, MedicinasState state) => [
    _VerdictCard(
      veredicto: MedicinaVeredicto.noEncontrado,
      body: state.noResultMessage,
    ),
    const SizedBox(height: 16),
    CkButton(label: 'Buscar otra vez', fullWidth: true, onPressed: _another),
  ];

  List<Widget> _verdict(BuildContext context, MedicinasState state) {
    final medicina = state.selected!;
    final text = Theme.of(context).textTheme;
    final generado = state.generado;
    return [
      Semantics(
        header: true,
        child: Text(medicina.producto, style: text.titleMedium),
      ),
      const SizedBox(height: 12),
      _VerdictCard(veredicto: medicina.veredicto, body: medicina.body),
      const SizedBox(height: 16),
      _DetailsCard(medicina: medicina),
      const SizedBox(height: 12),
      Text(medicinasDisclaimer, style: text.bodyLarge),
      const SizedBox(height: 8),
      const AvisoMedico(),
      if (generado != null) ...[
        const SizedBox(height: 8),
        Text(
          'Lista del INVIMA al ${fechaLarga(generado)}.',
          style: text.bodyMedium?.copyWith(color: context.ck.textSecondary),
        ),
      ],
      const SizedBox(height: 16),
      RecordatorioPanel(medicina: medicina.producto),
      const TeSirvio(pantalla: 'medicina'),
      const SizedBox(height: 16),
      CkButton(
        label: 'Revisar otra medicina',
        fullWidth: true,
        onPressed: _another,
      ),
    ];
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({required this.medicina, required this.onTap});

  final Medicina medicina;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final detalle = [?medicina.titular, medicina.veredicto.chip].join(' · ');
    return Semantics(
      button: true,
      label: '${medicina.producto}, $detalle',
      onTap: onTap,
      excludeSemantics: true,
      child: MiradorCard(
        onTap: onTap,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      medicina.producto,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      detalle,
                      style: text.bodyMedium?.copyWith(
                        color: context.ck.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(CkIcons.chevronRight, color: context.ck.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}

class _VerdictCard extends StatelessWidget {
  const _VerdictCard({required this.veredicto, required this.body});

  final MedicinaVeredicto veredicto;
  final String body;

  @override
  Widget build(BuildContext context) => MiradorVerdictCard(
    key: const ValueKey('medicina-verdict-card'),
    tone: veredicto.tone,
    chip: veredicto.chip,
    title: veredicto.title,
    body: body,
    liveRegion: true,
  );
}

class _DetailsCard extends StatelessWidget {
  const _DetailsCard({required this.medicina});

  final Medicina medicina;

  @override
  Widget build(BuildContext context) {
    final rows = [
      ('Laboratorio', medicina.titular),
      (
        'Ingrediente activo',
        medicina.principios.isEmpty ? null : medicina.principios.join(', '),
      ),
      ('Forma', [?medicina.forma, ?medicina.via].join(' · ')),
      (
        'Presentaciones',
        medicina.presentaciones.isEmpty
            ? null
            : medicina.presentaciones.join('\n'),
      ),
      ('Registro', medicina.registro),
    ].where((row) => row.$2 != null && row.$2!.isNotEmpty).toList();
    final text = Theme.of(context).textTheme;
    return MiradorCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final (index, row) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: 12),
            Text(
              row.$1,
              style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              row.$2!,
              style: text.bodyMedium?.copyWith(color: context.ck.textSecondary),
            ),
          ],
        ],
      ),
    );
  }
}
