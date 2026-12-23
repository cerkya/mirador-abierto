import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../empresas/revisar_screen.dart' show UrlOpener;
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'dias_habiles.dart';
import 'dias_habiles_strip.dart';
import 'mis_quejas.dart';
import 'mis_quejas_cubit.dart';
import 'peticion.dart';
import 'quejas_widgets.dart';

const quejasVaciasTexto =
    'Aquí verás cuántos días hábiles le quedan a cada queja que envíes.';
const siNoRespondenTitulo = '¿Y si no responden?';
const tutelaEnlace = 'Cómo pedir una tutela';

String notaDeFestivos(QuejaEnviada q, DateTime hoy) {
  final festivos = festivosDelPlazo(q.radicacion, q.plazo);
  if (festivos.isEmpty) return '';
  String dia(DateTime f) =>
      fechaEnPalabras(f, conDia: false).replaceFirst(' de ${f.year}', '');
  final todosPasaron = festivos.every((f) => f.isBefore(hoy));
  if (festivos.length == 1) {
    final f = festivos.single;
    return 'El ${dia(f)} ${f.isBefore(hoy) ? 'fue' : 'es'} festivo y no cuenta.';
  }
  final lista = festivos.map(dia).toList();
  final ultimo = lista.removeLast();
  return 'Los festivos del ${lista.join(', ')} y $ultimo '
      '${todosPasaron ? 'no contaron' : 'no cuentan'}.';
}

TextStyle _cifra(BuildContext context, double size, {Color? color}) =>
    quejaTexto(
      context,
      size: size,
      weight: FontWeight.w600,
      color: color,
    ).copyWith(
      height: 1,
      letterSpacing: -size * 0.05,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

/// The filed petitions, their deadlines and the way out when nobody answers.
class MisQuejasLista extends StatelessWidget {
  const MisQuejasLista({required this.onTutela, super.key});

  final VoidCallback onTutela;

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<MisQuejasCubit, MisQuejasState>(
        builder: (context, state) {
          final aviso = state.aviso;
          final tokens = context.mirador;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (state.items.isEmpty && state.respondidas.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text(
                    quejasVaciasTexto,
                    style: quejaTexto(context, secundario: true),
                  ),
                ),
              for (final q in state.items)
                Container(
                  margin: const EdgeInsets.only(bottom: 22),
                  child: _QuejaPendiente(queja: q, state: state),
                ),
              if (state.items.isNotEmpty)
                _SiNoResponden(state: state, onTutela: onTutela),
              if (state.respondidas.isNotEmpty) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 22, bottom: 6),
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Resueltas',
                      style: quejaTexto(
                        context,
                        size: 15,
                        weight: FontWeight.w600,
                        secundario: true,
                      ),
                    ),
                  ),
                ),
                DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: BoxDecoration(
                    border: Border(top: BorderSide(color: tokens.hairline)),
                  ),
                  child: Column(
                    children: [
                      for (final q in state.respondidas) _QuejaResuelta(q),
                    ],
                  ),
                ),
              ],
              if (aviso != null)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(aviso, style: quejaTexto(context, size: 15)),
                  ),
                ),
            ],
          );
        },
      );
}

class _QuejaPendiente extends StatelessWidget {
  const _QuejaPendiente({required this.queja, required this.state});

  final QuejaEnviada queja;
  final MisQuejasState state;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final hoy = state.hoy;
    final vencida = state.vencida(queja);
    final restan = vencida ? 0 : diasHabilesEntre(hoy, queja.plazo);
    final vence = !vencida && restan == 0;
    final avance = avanceDelPlazo(queja.radicacion, hoy);
    final nota = notaDeFestivos(queja, hoy);
    final secundario = quejaTexto(context, size: 16, secundario: true);
    final pequeno = quejaTexto(
      context,
      size: 13,
      color: context.ck.textSecondary,
    );
    final colorCifra = vencida ? tokens.statusRed : context.ck.textPrimary;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          vencida
              ? 'Plazo vencido · ${queja.destino} · ${queja.tema.titulo}'
              : '${queja.destino} · ${queja.tema.titulo}',
          style: quejaTexto(
            context,
            size: 15,
            weight: FontWeight.w600,
            color: vencida ? tokens.statusRed : context.ck.textSecondary,
          ),
        ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            children: [
              TextSpan(
                text: vence ? 'Hoy' : '$restan',
                style: _cifra(context, 72, color: colorCifra),
              ),
              TextSpan(
                text: vence
                    ? ' vence el plazo'
                    : restan == 1
                    ? ' día hábil'
                    : ' días hábiles',
                style: quejaTexto(
                  context,
                  size: 20,
                  weight: FontWeight.w500,
                  color: colorCifra,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Text.rich(
          TextSpan(
            style: secundario,
            children: [
              TextSpan(
                text:
                    'Por ley tienen $diasParaResponder días hábiles. Deben '
                    'responderte a más tardar el ',
              ),
              TextSpan(
                text:
                    '${fechaEnPalabras(queja.plazo, conDia: true).replaceFirst(' de ${queja.plazo.year}', '')}.',
                style: quejaTexto(context, size: 16, weight: FontWeight.w700),
              ),
            ],
          ),
        ),
        if (queja.radicado case final radicado?) ...[
          const SizedBox(height: 4),
          Text('Radicado: $radicado', style: secundario),
        ],
        if (vencida) ...[
          const SizedBox(height: 4),
          Text(quejaRestanteTexto(queja, hoy), style: secundario),
        ],
        const SizedBox(height: 14),
        DiasHabilesStrip(hechos: avance.hechos, hoy: avance.hoy),
        const SizedBox(height: 8),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Text(
                'Enviada ${fechaCorta(queja.radicacion)}',
                style: pequeno,
              ),
            ),
            if (avance.hoy != null || vencida || vence)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Hoy',
                  style: pequeno.copyWith(
                    color: tokens.link,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            Expanded(
              child: Text(
                fechaCorta(queja.plazo),
                textAlign: TextAlign.end,
                style: pequeno,
              ),
            ),
          ],
        ),
        if (nota.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(nota, style: pequeno),
        ],
        if (vencida) ...[
          const SizedBox(height: 12),
          CkButton(
            label: 'Quejarme ante la Superintendencia',
            icon: CkIcons.openInNew,
            variant: CkButtonVariant.secondary,
            fullWidth: true,
            onPressed: () => context.read<UrlOpener>()(queja.tema.canal),
          ),
        ],
        const SizedBox(height: 8),
        CkButton(
          label: 'Ya me respondieron',
          icon: CkIcons.check,
          variant: CkButtonVariant.ghost,
          fullWidth: true,
          onPressed: () => context.read<MisQuejasCubit>().responder(queja),
        ),
      ],
    );
  }
}

class _SiNoResponden extends StatelessWidget {
  const _SiNoResponden({required this.state, required this.onTutela});

  final MisQuejasState state;
  final VoidCallback onTutela;

  @override
  Widget build(BuildContext context) {
    final plazo = state.items.first.plazo;
    final enlace = quejaTexto(
      context,
      weight: FontWeight.w600,
      color: context.mirador.link,
    );
    return MiradorCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            siNoRespondenTitulo,
            style: quejaTexto(context, weight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Text(
            'Si pasa el ${fechaEnPalabras(plazo, conDia: false).replaceFirst(' de ${plazo.year}', '')} '
            'sin respuesta, puedes pedir una tutela. Es gratis y no necesitas '
            'abogado.',
            style: quejaTexto(context, size: 15, secundario: true),
          ),
          Semantics(
            button: true,
            label: tutelaEnlace,
            onTap: onTutela,
            excludeSemantics: true,
            child: InkWell(
              onTap: onTutela,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Flexible(child: Text(tutelaEnlace, style: enlace)),
                    const SizedBox(width: 6),
                    Icon(
                      CkIcons.arrowForward,
                      size: 18,
                      color: context.mirador.link,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _QuejaResuelta extends StatelessWidget {
  const _QuejaResuelta(this.queja);

  final QuejaEnviada queja;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final dia = queja.respondida!;
    return Container(
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: tokens.hairline)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${queja.destino} · ${queja.tema.titulo}',
                  style: quejaTexto(context, weight: FontWeight.w600),
                ),
                Text(
                  'Respondida el ${fechaCorta(dia)}',
                  style: quejaTexto(
                    context,
                    size: 13,
                    color: context.ck.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'Resuelta',
                style: quejaTexto(
                  context,
                  size: 15,
                  weight: FontWeight.w600,
                  color: tokens.statusGreen,
                ),
              ),
              TextButton(
                style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: tokens.link,
                ),
                onPressed: () => context.read<MisQuejasCubit>().quitar(queja),
                child: const Text('Quitar'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
