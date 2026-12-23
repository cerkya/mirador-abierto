import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../analitica/te_sirvio.dart';
import '../compartir/card_sharer.dart';
import '../compartir/mirador_link.dart';
import '../compartir/share_card.dart';
import '../revisar/mirador_verdict_card.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'denunciar_empresa.dart';
import 'empresa_models.dart';
import 'revisar_cubit.dart';
import 'revisar_state.dart';
import 'veredicto_copy.dart';

/// Opens a link outside the app and reports whether it opened.
typedef UrlOpener = Future<bool> Function(Uri url);

const _signals = [
  'Te piden plata antes de firmar o de ver lo que compras.',
  'La cuenta para pagar está a nombre de una persona y no de la empresa.',
  'El nombre del contrato no es el del registro.',
  'No renovó su registro este año.',
  'Solo te dan un WhatsApp, sin dirección ni teléfono fijo.',
];

class RevisarScreen extends StatefulWidget {
  const RevisarScreen({super.key});

  @override
  State<RevisarScreen> createState() => _RevisarScreenState();
}

class _RevisarScreenState extends State<RevisarScreen> {
  final _controller = TextEditingController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _search() => context.read<RevisarCubit>().search(_controller.text);

  void _another() {
    _controller.clear();
    context.read<RevisarCubit>().reset();
  }

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RevisarCubit>();
    return BlocBuilder<RevisarCubit, RevisarState>(
      builder: (context, state) => ListView(
        padding: const EdgeInsets.all(16),
        children: switch (state.status) {
          RevisarStatus.form => _form(context),
          RevisarStatus.loading => _loading(context),
          RevisarStatus.candidates => _candidates(context, state, cubit),
          RevisarStatus.verdict => _verdict(context, state),
          RevisarStatus.noResult => _message(
            context,
            state.noResultMessage,
            'Buscar otra vez',
            cubit.reset,
          ),
          RevisarStatus.invalid => _message(
            context,
            state.invalidMessage,
            'Escribir otro',
            cubit.reset,
          ),
          RevisarStatus.offline => _message(
            context,
            revisarOfflineMessage,
            'Intentar otra vez',
            cubit.retry,
          ),
          RevisarStatus.failure => _message(
            context,
            revisarFailureMessage,
            'Intentar otra vez',
            cubit.retry,
          ),
        },
      ),
    );
  }

  List<Widget> _form(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        header: true,
        child: Text(revisarTitle, style: text.headlineMedium),
      ),
      const SizedBox(height: 12),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(CkIcons.info, color: context.mirador.link),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Si el nombre no aparece, prueba con el NIT. Es el número de la empresa.',
              style: text.bodyLarge,
            ),
          ),
        ],
      ),
      const SizedBox(height: 16),
      CkInput(
        label: 'Nombre o NIT',
        placeholder: 'Ej.: Bancolombia o 890903938',
        helper: 'El NIT puede llevar puntos y guion.',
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

  List<Widget> _loading(BuildContext context) => [
    Semantics(
      liveRegion: true,
      child: Text(
        revisarLoadingMessage,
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

  List<Widget> _candidates(
    BuildContext context,
    RevisarState state,
    RevisarCubit cubit,
  ) {
    return [
      Semantics(
        header: true,
        child: Text(
          revisarCandidatesTitle,
          style: Theme.of(context).textTheme.headlineSmall,
        ),
      ),
      const SizedBox(height: 12),
      for (final empresa in state.candidates) ...[
        _CandidateRow(empresa: empresa, onTap: () => cubit.pick(empresa)),
        const SizedBox(height: 8),
      ],
      Align(
        alignment: Alignment.centerLeft,
        child: TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: cubit.reset,
          child: const Text('Escribir otro nombre'),
        ),
      ),
    ];
  }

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

  List<Widget> _verdict(BuildContext context, RevisarState state) {
    final verificacion = state.verificacion!;
    final empresa = verificacion.empresa;
    final nombre = empresa?.nombre ?? state.nombre;
    final header = [
      if (nombre.isNotEmpty) nombre,
      if (empresa != null && empresa.nit.isNotEmpty)
        'NIT ${empresa.nitFormateado}',
      if (empresa?.ciudad != null) empresa!.ciudad!,
    ].join(' · ');
    final text = Theme.of(context).textTheme;
    return [
      if (header.isNotEmpty)
        Semantics(header: true, child: Text(header, style: text.titleMedium)),
      const SizedBox(height: 12),
      _VerdictCard(veredicto: verificacion.veredicto),
      const SizedBox(height: 16),
      _SourcesCard(fuentes: verificacion.fuentes),
      const SizedBox(height: 8),
      const _ScamSignals(),
      const TeSirvio(pantalla: 'empresa'),
      const SizedBox(height: 16),
      CkButton(
        label: verificacion.veredicto.vigilada
            ? 'Compartir'
            : 'Avisarle a mi familia',
        icon: CkIcons.share,
        fullWidth: true,
        onPressed: () =>
            _shareWithFamily(nombre, verificacion.veredicto, empresa?.nit),
      ),
      if (!verificacion.veredicto.vigilada) ...[
        const SizedBox(height: 12),
        const DenunciarEmpresa(),
      ],
      const SizedBox(height: 12),
      CkButton(
        label: 'Revisar otra empresa',
        variant: CkButtonVariant.secondary,
        fullWidth: true,
        onPressed: _another,
      ),
    ];
  }

  Future<void> _shareWithFamily(
    String nombre,
    Veredicto veredicto,
    String? nit,
  ) {
    final enlace = nit == null ? null : MiradorLink.parse('/ver/empresa/$nit');
    return showShareCard(
      context,
      ShareCardData(
        chip: veredicto.chip,
        tono: veredicto.tone,
        titulo: nombre.isEmpty ? veredicto.title : nombre,
        lineas: [if (nombre.isNotEmpty) veredicto.title, veredicto.body],
        fuente:
            'Revisado con el RUES, la Superfinanciera y otras fuentes '
            'públicas.',
        enlace: enlace?.uri,
      ),
    );
  }
}

class _CandidateRow extends StatelessWidget {
  const _CandidateRow({required this.empresa, required this.onTap});

  final Empresa empresa;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final detalle = empresa.detalle;
    return Semantics(
      button: true,
      label: detalle.isEmpty ? empresa.nombre : '${empresa.nombre}, $detalle',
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
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      empresa.nombre,
                      style: text.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (detalle.isNotEmpty)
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
  const _VerdictCard({required this.veredicto});

  final Veredicto veredicto;

  @override
  Widget build(BuildContext context) => MiradorVerdictCard(
    key: const ValueKey('verdict-card'),
    tone: veredicto.tone,
    chip: veredicto.chip,
    title: veredicto.title,
    body: veredicto.body,
  );
}

class _SourcesCard extends StatelessWidget {
  const _SourcesCard({required this.fuentes});

  final List<Fuente> fuentes;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return MiradorCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              'Lo que revisamos en ${fuentes.length} fuentes',
              style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ),
          for (final fuente in fuentes) ...[
            const SizedBox(height: 12),
            _SourceRow(fuente: fuente),
          ],
        ],
      ),
    );
  }
}

class _SourceRow extends StatelessWidget {
  const _SourceRow({required this.fuente});

  final Fuente fuente;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final detalle = fuente.estado == FuenteEstado.pendiente
        ? 'Aún no la revisamos'
        : fuente.detalle;
    final tokens = context.mirador;
    final color = switch (fuente.estado) {
      FuenteEstado.ok => tokens.statusGreen,
      FuenteEstado.alerta => tokens.statusRed,
      FuenteEstado.noAparece => tokens.statusAmber,
      FuenteEstado.pendiente => context.ck.textSecondary,
    };
    final icon = switch (fuente.estado) {
      FuenteEstado.ok => CkIcons.checkCircle,
      FuenteEstado.alerta => CkIcons.securityBad,
      FuenteEstado.noAparece => CkIcons.securityWarning,
      FuenteEstado.pendiente => CkIcons.clockAccess,
    };
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: color, size: 22),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${fuente.nombre}: ${fuente.estado.word}',
                style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w600),
              ),
              if (detalle != null)
                Text(
                  detalle,
                  style: text.bodyMedium?.copyWith(
                    color: context.ck.textSecondary,
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ScamSignals extends StatelessWidget {
  const _ScamSignals();

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: ExpansionTile(
        tilePadding: EdgeInsets.zero,
        title: Text(
          'Señales de estafa',
          style: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final signal in _signals)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    CkIcons.securityWarning,
                    size: 20,
                    color: context.mirador.statusAmber,
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(signal, style: text.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
