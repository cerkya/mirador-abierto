import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../empresas/revisar_screen.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_header.dart' show miradorGutter;
import '../ui/mirador_tokens.dart';
import 'mis_quejas_widgets.dart';
import 'queja_tema.dart';
import 'quejas_carta.dart';
import 'quejas_cubit.dart';
import 'quejas_formulario.dart';
import 'quejas_radicar.dart';
import 'quejas_state.dart';
import 'quejas_widgets.dart';

const nuevaQuejaTitulo = 'Escribir una queja nueva';

const ayudaGratis =
    'Si necesitas ayuda, la Personería, la Defensoría del Pueblo y los '
    'consultorios jurídicos de las universidades te asesoran gratis.';

class QuejasScreen extends StatelessWidget {
  const QuejasScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<QuejasCubit>();
    return BlocBuilder<QuejasCubit, QuejasState>(
      builder: (context, state) => PopScope(
        canPop: state.step == QuejasStep.temas,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) cubit.atras();
        },
        child: switch (state.step) {
          QuejasStep.temas => _Temas(cubit: cubit),
          QuejasStep.como => _Como(state: state, cubit: cubit),
          QuejasStep.tutela => _Tutela(state: state, cubit: cubit),
          QuejasStep.preguntas => Formulario(state: state, cubit: cubit),
          QuejasStep.carta => CartaCompleta(state: state, cubit: cubit),
          QuejasStep.radicar => Radicar(state: state, cubit: cubit),
        },
      ),
    );
  }
}

Future<void> abrirEnlace(
  BuildContext context,
  Uri url, {
  String failure = 'No pudimos abrir el enlace.',
}) async {
  final opener = context.read<UrlOpener>();
  final messenger = ScaffoldMessenger.of(context);
  final opened = await opener(url);
  if (!opened) {
    messenger.showSnackBar(SnackBar(content: Text(failure)));
  }
}

class _Temas extends StatelessWidget {
  const _Temas({required this.cubit});

  final QuejasCubit cubit;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.fromLTRB(miradorGutter, 22, miradorGutter, 24),
    children: [
      MisQuejasLista(onTutela: cubit.verTutela),
      const SizedBox(height: 22),
      _BotonNueva(onTap: () => _elegirTema(context)),
      const SizedBox(height: 14),
      Text(quejasTip, style: quejaTexto(context, size: 13, secundario: true)),
      const SizedBox(height: 6),
      Text(ayudaGratis, style: quejaTexto(context, size: 13, secundario: true)),
    ],
  );

  Future<void> _elegirTema(BuildContext context) async {
    final tema = await showModalBottomSheet<QuejaTema>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => const _ElegirTema(),
    );
    if (tema != null) cubit.elegirTema(tema);
  }
}

class _BotonNueva extends StatelessWidget {
  const _BotonNueva({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return Semantics(
      button: true,
      label: nuevaQuejaTitulo,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: tokens.chosen,
        borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 56),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(CkIcons.add, size: 20, color: tokens.onChosen),
                  const SizedBox(width: 8),
                  Flexible(
                    child: Text(
                      nuevaQuejaTitulo,
                      textAlign: TextAlign.center,
                      style: quejaTexto(
                        context,
                        weight: FontWeight.w600,
                        color: tokens.onChosen,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ElegirTema extends StatelessWidget {
  const _ElegirTema();

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: miradorGutter),
            child: Semantics(
              header: true,
              child: Text(
                quejasTitle,
                style: quejaTexto(context, size: 20, weight: FontWeight.w600),
              ),
            ),
          ),
          const SizedBox(height: 8),
          for (final (i, tema) in QuejaTema.values.indexed)
            QuejaFila(
              icon: tema.icon,
              titulo: tema.titulo,
              subtitulo: tema.subtitulo,
              divisor: i > 0,
              onTap: () => Navigator.of(context).pop(tema),
            ),
          const SizedBox(height: 12),
        ],
      ),
    ),
  );
}

class _Como extends StatelessWidget {
  const _Como({required this.state, required this.cubit});

  final QuejasState state;
  final QuejasCubit cubit;

  @override
  Widget build(BuildContext context) {
    final tema = state.tema!;
    final pasos = state.pasosVista;
    return QuejaPagina(
      titulo: tema.titulo,
      subtitulo: tema.subtitulo,
      volver: 'Quejas',
      onVolver: cubit.atras,
      children: [
        if (tema == QuejaTema.salud) ...[
          QuejaNota(
            icon: CkIcons.emergency,
            tone: CkSemantic.error,
            titulo: '¿Es urgente para tu salud o tu vida?',
            texto:
                'Pon una tutela. La Personería o la Defensoría del Pueblo te ayudan gratis.',
            accion: Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Semantics(
                button: true,
                label: 'Cómo pedir una tutela',
                onTap: cubit.verTutela,
                excludeSemantics: true,
                child: MiradorCard(
                  radius: 12,
                  onTap: cubit.verTutela,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 48),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Cómo pedir una tutela',
                            style: quejaTexto(
                              context,
                              weight: FontWeight.w600,
                              color: context.mirador.link,
                            ),
                          ),
                        ),
                        Icon(
                          CkIcons.chevronRight,
                          size: 20,
                          color: context.mirador.link,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
        ],
        QuejaTarjeta(
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, (titulo, detalle)) in pasos.indexed)
                _PasoFila(
                  numero: i + 1,
                  titulo: titulo,
                  detalle: detalle,
                  ultimo: i == pasos.length - 1,
                  accion: switch (i) {
                    0 => CkButton(
                      label: 'Escribir mi carta',
                      icon: CkIcons.descriptionField,
                      fullWidth: true,
                      onPressed: cubit.empezarCarta,
                    ),
                    2 => Align(
                      alignment: Alignment.centerLeft,
                      child: CkButton(
                        label: 'Ir a la ${tema.entidad}',
                        icon: CkIcons.openInNew,
                        variant: CkButtonVariant.ghost,
                        onPressed: () => abrirEnlace(context, tema.canal),
                      ),
                    ),
                    _ => null,
                  },
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'Mirador no envía la carta: la radicas tú. Así queda a tu nombre y con tu número de radicado.',
            style: quejaTexto(context, size: 15, secundario: true),
          ),
        ),
      ],
    );
  }
}

class _PasoFila extends StatelessWidget {
  const _PasoFila({
    required this.numero,
    required this.titulo,
    required this.detalle,
    required this.ultimo,
    this.accion,
  });

  final int numero;
  final String titulo;
  final String detalle;
  final bool ultimo;
  final Widget? accion;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final activo = numero == 1;
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ExcludeSemantics(
            child: Column(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: activo ? tokens.chosen : tokens.soft,
                    border: Border.all(color: tokens.hairline, width: 2),
                  ),
                  child: Text(
                    '$numero',
                    style: quejaTexto(
                      context,
                      size: 15,
                      weight: FontWeight.w700,
                      color: activo
                          ? tokens.onChosen
                          : context.ck.textSecondary,
                    ),
                  ),
                ),
                if (!ultimo)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: tokens.hairline,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(top: 4, bottom: ultimo ? 4 : 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    titulo,
                    style: quejaTexto(context, weight: FontWeight.w600),
                  ),
                  if (detalle.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      detalle,
                      style: quejaTexto(context, size: 15, secundario: true),
                    ),
                  ],
                  if (accion != null) ...[const SizedBox(height: 8), accion!],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tutela extends StatelessWidget {
  const _Tutela({required this.state, required this.cubit});

  final QuejasState state;
  final QuejasCubit cubit;

  @override
  Widget build(BuildContext context) => QuejaPagina(
    titulo: 'Cómo pedir una tutela',
    subtitulo: tutelaIntro,
    volver: state.tema?.titulo ?? 'Quejas',
    onVolver: cubit.atras,
    children: [
      QuejaTarjeta(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (final (i, paso) in tutelaPasos.indexed)
              _PasoFila(
                numero: i + 1,
                titulo: paso,
                detalle: '',
                ultimo: i == tutelaPasos.length - 1,
              ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      QuejaNota(
        icon: CkIcons.info,
        tone: CkSemantic.info,
        texto: 'Mirador no escribe la tutela por ti. $ayudaGratis',
      ),
    ],
  );
}
