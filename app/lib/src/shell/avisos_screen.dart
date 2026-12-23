import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../ajustes/ajustes_screen.dart';
import '../avisos/aviso_fila.dart';
import '../avisos/avisos.dart';
import '../medicinas/recordatorios_cubit.dart';
import '../quejas/mis_quejas_cubit.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_tokens.dart';

const avisosTodoAlDia = 'Todo al día. No tienes avisos pendientes.';
const avisosQueRecibesTitulo = 'Qué avisos recibes';
const avisosQueRecibesTexto =
    'Quejas que vencen y recordatorios de medicina que programaste.';
const avisosElegir = 'Elegir qué avisos recibo';

class AvisosScreen extends StatelessWidget {
  const AvisosScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final quejas = context.watch<MisQuejasCubit>().state;
    final recordatorios = context.watch<RecordatoriosCubit>().state;
    final avisos = construirAvisos(
      recordatorios: recordatorios.items,
      quejas: quejas.items,
      hoy: quejas.hoy,
    );
    return Scaffold(
      body: SafeArea(
        child: ListView(
          key: const ValueKey('screen-avisos'),
          padding: const EdgeInsets.fromLTRB(
            miradorGutter,
            0,
            miradorGutter,
            24,
          ),
          children: [
            const _Volver(),
            const MiradorHeader(title: 'Avisos'),
            const SizedBox(height: 8),
            if (avisos.alDia)
              const _AlDia()
            else
              for (final seccion in [AvisoSeccion.hoy, AvisoSeccion.estaSemana])
                _Seccion(seccion: seccion, items: avisos.de(seccion)),
            _Seccion(
              seccion: AvisoSeccion.antes,
              items: avisos.de(AvisoSeccion.antes),
            ),
            const SizedBox(height: 8),
            const _QueRecibes(),
          ],
        ),
      ),
    );
  }
}

class _Volver extends StatelessWidget {
  const _Volver();

  @override
  Widget build(BuildContext context) {
    final link = context.mirador.link;
    return Align(
      alignment: Alignment.centerLeft,
      child: Tooltip(
        message: 'Volver a Hoy',
        child: Semantics(
          button: true,
          label: 'Volver a Hoy',
          onTap: () => Navigator.of(context).maybePop(),
          excludeSemantics: true,
          child: InkWell(
            onTap: () => Navigator.of(context).maybePop(),
            borderRadius: BorderRadius.circular(22),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(CkIcons.arrowBack, size: 20, color: link),
                    const SizedBox(width: 4),
                    Text(
                      'Hoy',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w500,
                        color: link,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Seccion extends StatelessWidget {
  const _Seccion({required this.seccion, required this.items});

  final AvisoSeccion seccion;
  final List<Aviso> items;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return Padding(
      key: ValueKey('avisos-seccion-${seccion.name}'),
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 8),
            child: Semantics(
              header: true,
              child: Text(
                seccion.titulo,
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                  color: context.ck.textPrimary,
                ),
              ),
            ),
          ),
          MiradorCard(
            child: Column(
              children: [
                for (var i = 0; i < items.length; i++) ...[
                  if (i > 0) const SeparadorDeFilas(),
                  FilaDeAviso.de(items[i]),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AlDia extends StatelessWidget {
  const _AlDia();

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    return Padding(
      key: const ValueKey('avisos-al-dia'),
      padding: const EdgeInsets.only(bottom: 16),
      child: MiradorCard(
        padding: const EdgeInsets.all(18),
        child: Semantics(
          liveRegion: true,
          child: Row(
            children: [
              Icon(CkIcons.checkCircle, size: 28, color: tokens.statusGreen),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  avisosTodoAlDia,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w500,
                    color: context.ck.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QueRecibes extends StatelessWidget {
  const _QueRecibes();

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final link = context.mirador.link;
    return MiradorCard(
      radius: 28,
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(
              avisosQueRecibesTitulo,
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: ck.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            avisosQueRecibesTexto,
            style: TextStyle(
              fontSize: 16,
              height: 1.35,
              color: ck.textSecondary,
            ),
          ),
          const SizedBox(height: 8),
          Semantics(
            container: true,
            button: true,
            label: avisosElegir,
            onTap: () => _abrirAjustes(context),
            excludeSemantics: true,
            child: InkWell(
              onTap: () => _abrirAjustes(context),
              borderRadius: BorderRadius.circular(12),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 48),
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        avisosElegir,
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w600,
                          color: link,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(CkIcons.chevronRight, size: 20, color: link),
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

Future<void> _abrirAjustes(BuildContext context) => Navigator.of(
  context,
).push(MaterialPageRoute<void>(builder: (_) => const AjustesScreen()));
