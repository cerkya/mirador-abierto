import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../analitica/te_sirvio.dart';
import '../empresas/revisar_screen.dart' show UrlOpener;
import '../settings/municipio_campo.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'clinica.dart';
import 'clinica_mapa.dart';
import 'clinicas_copy.dart';
import 'clinicas_cubit.dart';
import 'clinicas_state.dart';

class ClinicasScreen extends StatefulWidget {
  const ClinicasScreen({super.key});

  @override
  State<ClinicasScreen> createState() => _ClinicasScreenState();
}

class _ClinicasScreenState extends State<ClinicasScreen> {
  final _consulta = TextEditingController();
  final _municipio = TextEditingController();
  late final _elegido = MunicipioCampo(_municipio);

  @override
  void initState() {
    super.initState();
    _elegido.llenar(context);
  }

  @override
  void dispose() {
    _consulta.dispose();
    _municipio.dispose();
    super.dispose();
  }

  void _buscar() {
    FocusScope.of(context).unfocus();
    context.read<ClinicasCubit>().buscar(
      _consulta.text,
      municipio: _municipio.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return _elegido.escuchar(
      BlocBuilder<ClinicasCubit, ClinicasState>(
        builder: (context, state) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Semantics(
              header: true,
              child: Text(clinicasTitle, style: text.headlineMedium),
            ),
            const SizedBox(height: 8),
            Text(clinicasIntro, style: text.bodyLarge),
            const SizedBox(height: 24),
            CkInput(
              label: 'Nombre o NIT',
              placeholder: 'Ej.: Hospital San Rafael',
              controller: _consulta,
              textInputAction: TextInputAction.next,
            ),
            const SizedBox(height: 12),
            CkInput(
              label: 'Municipio (opcional)',
              placeholder: 'Ej.: Leticia',
              controller: _municipio,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _buscar(),
            ),
            const SizedBox(height: 16),
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _consulta,
              builder: (context, value, _) => CkButton(
                label: 'Revisar en el REPS',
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
            Text(clinicasPrivacidad, style: text.bodyMedium),
          ],
        ),
      ),
    );
  }

  List<Widget> _resultados(BuildContext context, ClinicasState state) {
    final text = Theme.of(context).textTheme;
    final busqueda = state.busqueda;
    Widget mensaje(String m) =>
        Semantics(liveRegion: true, child: Text(m, style: text.titleMedium));
    Widget corte() => switch (clinicasCorteMessage(busqueda?.fechaCorte)) {
      final c? => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Text(c, style: text.bodyMedium),
      ),
      null => const SizedBox(height: 8),
    };
    return switch (state.status) {
      ClinicasStatus.inicio => const [],
      ClinicasStatus.buscando => [
        mensaje(clinicasBuscandoMessage),
        const SizedBox(height: 12),
        const CkSkeletonGroup(child: CkSkeletonBox(height: 200)),
      ],
      ClinicasStatus.offline => [mensaje(clinicasOfflineMessage)],
      ClinicasStatus.failure => [mensaje(clinicasFailureMessage)],
      ClinicasStatus.noEncontrada => [
        _Veredicto(
          titulo: clinicaNoEncontradaTitle,
          icono: CkIcons.securityWarning,
          color: context.mirador.statusAmber,
        ),
        const SizedBox(height: 8),
        Text(
          clinicaNoEncontradaMessage(state.consulta, busqueda?.fechaCorte),
          style: text.bodyLarge,
        ),
        if (busqueda != null)
          CkButton(
            label: 'Buscar en el REPS',
            icon: CkIcons.arrowUpRight,
            variant: CkButtonVariant.secondary,
            fullWidth: true,
            onPressed: () =>
                context.read<UrlOpener>()(Uri.parse(busqueda.urlReps)),
          ),
      ],
      ClinicasStatus.encontrada => [
        _Veredicto(
          titulo: clinicaHabilitadaTitle,
          icono: CkIcons.securityGood,
          color: context.mirador.statusGreen,
        ),
        const SizedBox(height: 8),
        Text(clinicaConfirmaMessage, style: text.bodyLarge),
        const SizedBox(height: 8),
        mensaje(clinicasEncontradasMessage(state.resultados.length)),
        corte(),
        for (final c in state.resultados)
          _ClinicaCard(clinica: c, urlReps: busqueda!.urlReps),
        const TeSirvio(pantalla: 'clinica'),
      ],
    };
  }
}

class _Veredicto extends StatelessWidget {
  const _Veredicto({
    required this.titulo,
    required this.icono,
    required this.color,
  });

  final String titulo;
  final IconData icono;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Semantics(
      header: true,
      liveRegion: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(child: Icon(icono, color: color, size: 32)),
          const SizedBox(width: 8),
          Expanded(child: Text(titulo, style: text.headlineSmall)),
        ],
      ),
    );
  }
}

class _ClinicaCard extends StatelessWidget {
  const _ClinicaCard({required this.clinica, required this.urlReps});

  final Clinica clinica;
  final String urlReps;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final open = context.read<UrlOpener>();
    final comoLlegar = clinicaComoLlegarUri(clinica);
    final llamar = clinicaLlamarUri(clinica);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          MiradorCard(
            radius: 28,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (clinica.tieneUbicacion) ClinicaMapa(clinica: clinica),
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(clinica.prestador, style: text.titleSmall),
                      for (final linea in clinicaLineas(clinica)) ...[
                        const SizedBox(height: 4),
                        Text(linea, style: text.bodyLarge),
                      ],
                      const SizedBox(height: 8),
                      Text(clinicaServiciosMessage, style: text.bodyMedium),
                      const SizedBox(height: 8),
                      CkButton(
                        label: 'Ver en el REPS',
                        icon: CkIcons.arrowUpRight,
                        variant: CkButtonVariant.ghost,
                        fullWidth: true,
                        onPressed: () => open(Uri.parse(urlReps)),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (comoLlegar != null || llamar != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (comoLlegar != null)
                  Expanded(
                    child: CkButton(
                      label: 'Cómo llegar',
                      icon: CkIcons.navigation,
                      fullWidth: true,
                      onPressed: () => open(comoLlegar),
                    ),
                  ),
                if (comoLlegar != null && llamar != null)
                  const SizedBox(width: 12),
                if (llamar != null)
                  Expanded(
                    child: CkButton(
                      label: 'Llamar',
                      icon: CkIcons.call,
                      variant: CkButtonVariant.secondary,
                      fullWidth: true,
                      onPressed: () => open(llamar),
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
