import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../compartir/card_sharer.dart';
import '../compartir/mirador_link.dart';
import '../compartir/share_card.dart';
import '../empresas/revisar_screen.dart' show UrlOpener;
import '../settings/municipio_campo.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'obra.dart';
import 'obra_progreso.dart';
import 'obra_seguida.dart';
import 'obras_copy.dart';
import 'obras_cubit.dart';
import 'obras_state.dart';
import 'plata.dart';

class ObrasScreen extends StatefulWidget {
  const ObrasScreen({super.key});

  @override
  State<ObrasScreen> createState() => _ObrasScreenState();
}

class _ObrasScreenState extends State<ObrasScreen> {
  final _ciudad = TextEditingController();
  late final _municipio = MunicipioCampo(_ciudad);
  final _palabra = TextEditingController();

  @override
  void initState() {
    super.initState();
    _municipio.llenar(context);
  }

  @override
  void dispose() {
    _ciudad.dispose();
    _palabra.dispose();
    super.dispose();
  }

  void _buscar() {
    FocusScope.of(context).unfocus();
    context.read<ObrasCubit>().buscar(_ciudad.text, palabra: _palabra.text);
  }

  void _buscarEn(String ciudad) {
    _ciudad.text = ciudad;
    _buscar();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _municipio.escuchar(
      BlocBuilder<ObrasCubit, ObrasState>(
        builder: (context, state) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              header: true,
              child: Text(obrasTitle, style: text.headlineMedium),
            ),
            const SizedBox(height: 8),
            Text(obrasIntro, style: text.bodyLarge),
            if (state.seguidas.isNotEmpty) ...[
              const SizedBox(height: 24),
              Semantics(
                header: true,
                child: Text('Obras que sigues', style: text.titleLarge),
              ),
              const SizedBox(height: 8),
              if (state.conNovedades.length case final n when n > 0) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(obrasNovedadesMessage(n), style: text.bodyLarge),
                ),
                const SizedBox(height: 8),
              ],
              for (final s in state.seguidas)
                _ObraCard(obra: s.actual, seguida: true, novedad: s),
            ],
            const SizedBox(height: 24),
            CkInput(
              label: 'Municipio',
              placeholder: 'Ej.: Ibagué',
              controller: _ciudad,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            CkInput(
              label: 'Palabra de la obra (opcional)',
              placeholder: 'Ej.: puente, colegio, vía',
              controller: _palabra,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _buscar(),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _ciudad,
              builder: (context, value, _) => CkButton(
                label: 'Buscar obras',
                fullWidth: true,
                onPressed: value.text.trim().isEmpty ? null : _buscar,
              ),
            ),
            if (state.aviso case final aviso?) ...[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Text(aviso, style: text.bodyLarge),
              ),
            ],
            const SizedBox(height: 24),
            ..._resultados(context, state),
            const SizedBox(height: 16),
            Text(obrasPrivacidad, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }

  List<Widget> _resultados(BuildContext context, ObrasState state) {
    final text = Theme.of(context).textTheme;
    Widget mensaje(String m) =>
        Semantics(liveRegion: true, child: Text(m, style: text.titleMedium));
    return switch (state.status) {
      ObrasStatus.inicio => const [],
      ObrasStatus.buscando => [
        mensaje(obrasBuscandoMessage),
        const SizedBox(height: 12),
        const CkSkeletonGroup(
          child: Column(
            children: [
              CkSkeletonBox(height: 160),
              SizedBox(height: 12),
              CkSkeletonBox(height: 160),
            ],
          ),
        ),
      ],
      ObrasStatus.vacio => [
        ..._plata(context, state),
        mensaje(obrasVaciasMessage(state.ciudad)),
      ],
      ObrasStatus.offline => [mensaje(obrasOfflineMessage)],
      ObrasStatus.failure => [mensaje(obrasFailureMessage)],
      ObrasStatus.resultados => [
        ..._plata(context, state),
        mensaje(obrasEncontradasMessage(state.resultados.length)),
        const SizedBox(height: 8),
        for (final obra in state.resultados)
          _ObraCard(obra: obra, seguida: state.sigue(obra)),
      ],
    };
  }

  List<Widget> _plata(BuildContext context, ObrasState state) {
    final plata = state.plata;
    if (plata != null) {
      return [
        _PlataCard(plata: plata, onOtra: _buscarEn),
        const SizedBox(height: 16),
      ];
    }
    if (!state.plataFallo) return const [];
    final text = Theme.of(context).textTheme;
    return [
      Semantics(
        liveRegion: true,
        child: Text(plataFalloMessage, style: text.bodyLarge),
      ),
      const SizedBox(height: 16),
    ];
  }
}

class _PlataCard extends StatelessWidget {
  const _PlataCard({required this.plata, required this.onOtra});

  final Plata plata;
  final ValueChanged<String> onOtra;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    Widget titulo(String t) => Padding(
      padding: const EdgeInsets.only(top: 16, bottom: 4),
      child: Semantics(header: true, child: Text(t, style: text.titleSmall)),
    );
    return MiradorCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            liveRegion: true,
            child: Text(plataTitle(plata), style: text.titleMedium),
          ),
          const SizedBox(height: 8),
          Text(plataResumen(plata), style: text.bodyLarge),
          const SizedBox(height: 8),
          Text(plataFuenteMessage, style: text.bodyMedium),
          CkButton(
            label: 'Compartir esta plata',
            icon: CkIcons.share,
            variant: CkButtonVariant.ghost,
            fullWidth: true,
            onPressed: () => showShareCard(
              context,
              ShareCardData(
                titulo: plataTitle(plata),
                lineas: [plataResumen(plata)],
                fuente: plataFuenteMessage,
                enlace: PlataLink(plata.ciudad, plata.anio).uri,
              ),
            ),
          ),
          if (plata.porTipo.isNotEmpty) ...[
            titulo(plataGastoTitle),
            for (final g in plata.porTipo)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(plataLinea(g), style: text.bodyLarge),
              ),
          ],
          if (plata.porEntidad.isNotEmpty) ...[
            titulo(plataEntidadesTitle),
            for (final g in plata.porEntidad)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(plataLinea(g), style: text.bodyLarge),
              ),
          ],
          if (plata.mayores.isNotEmpty) ...[
            titulo(plataMayoresTitle),
            for (final c in plata.mayores) _PlataContratoTile(contrato: c),
          ],
          if (plata.otras.isNotEmpty) ...[
            titulo(plataOtrasTitle),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final otra in plata.otras)
                  CkChip(label: otra, onTap: () => onOtra(otra)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PlataContratoTile extends StatelessWidget {
  const _PlataContratoTile({required this.contrato});

  final PlataContrato contrato;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final url = contrato.url;
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(contrato.objeto, style: text.titleSmall),
          for (final linea in plataContratoLineas(contrato)) ...[
            const SizedBox(height: 4),
            Text(linea, style: text.bodyLarge),
          ],
          if (url != null)
            CkButton(
              label: 'Ver el contrato en el SECOP',
              icon: CkIcons.arrowUpRight,
              variant: CkButtonVariant.ghost,
              fullWidth: true,
              onPressed: () => context.read<UrlOpener>()(Uri.parse(url)),
            ),
        ],
      ),
    );
  }
}

class _ObraCard extends StatelessWidget {
  const _ObraCard({required this.obra, required this.seguida, this.novedad});

  final Obra obra;
  final bool seguida;

  /// The followed work, when its changes since the last look should show.
  final ObraSeguida? novedad;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final cubit = context.read<ObrasCubit>();
    final url = obra.url;
    final lineas = [
      ?obraLugar(obra),
      if (obra.estado case final estado?) 'Estado: $estado',
      ?obraPlata(obra),
      ?obraFechas(obra),
      if (obra.contratista case final c?) 'Contratista: $c',
      if (obra.entidad case final e?) 'Contrata: $e',
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: MiradorCard(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (obra.porcentajePagado case final pagado?)
              ObraProgreso(
                titulo: obra.objeto,
                porcentajePagado: pagado,
                tiempoPasado: obraTiempoPasado(obra, DateTime.now()),
              )
            else
              Text(obra.objeto, style: text.titleSmall),
            if (novedad case final n? when n.cambios.isNotEmpty) ...[
              const SizedBox(height: 8),
              Semantics(
                header: true,
                child: Text(
                  'Novedades',
                  style: text.titleSmall?.copyWith(color: context.mirador.link),
                ),
              ),
              for (final cambio in n.cambios) ...[
                const SizedBox(height: 4),
                Text(
                  cambio,
                  style: text.bodyLarge?.copyWith(fontWeight: FontWeight.w700),
                ),
              ],
              const SizedBox(height: 8),
              CkButton(
                label: 'Ya lo vi',
                icon: CkIcons.check,
                variant: CkButtonVariant.secondary,
                fullWidth: true,
                onPressed: () => cubit.visto(n),
              ),
              const SizedBox(height: 8),
            ],
            for (final linea in lineas) ...[
              const SizedBox(height: 4),
              Text(linea, style: text.bodyLarge),
            ],
            const SizedBox(height: 12),
            CkButton(
              label: seguida ? 'Dejar de seguir' : 'Seguir esta obra',
              icon: seguida ? CkIcons.bookmarkFilled : CkIcons.bookmarkAdd,
              variant: seguida
                  ? CkButtonVariant.ghost
                  : CkButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => seguida ? cubit.dejar(obra) : cubit.seguir(obra),
            ),
            CkButton(
              label: 'Compartir esta obra',
              icon: CkIcons.share,
              variant: CkButtonVariant.ghost,
              fullWidth: true,
              onPressed: () => showShareCard(
                context,
                ShareCardData(
                  titulo: obra.objeto,
                  lineas: lineas,
                  fuente: obraFuenteMessage,
                  enlace: ObraLink(obra.id).uri,
                ),
              ),
            ),
            if (url != null)
              CkButton(
                label: 'Ver el contrato en el SECOP',
                icon: CkIcons.arrowUpRight,
                variant: CkButtonVariant.ghost,
                fullWidth: true,
                onPressed: () => context.read<UrlOpener>()(Uri.parse(url)),
              ),
          ],
        ),
      ),
    );
  }
}
