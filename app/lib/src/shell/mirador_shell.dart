import 'package:core/core.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../ajustes/ajustes_screen.dart';
import '../avisos/avisos.dart';
import '../medicinas/recordatorios_cubit.dart';
import '../quejas/mis_quejas_cubit.dart';
import '../read_aloud/read_aloud_cubit.dart';
import '../settings/settings_cubit.dart';
import '../ui/mirador_tab_bar.dart';
import '../ui/mirador_top_bar.dart';
import 'avisos_screen.dart';
import 'enlaces_cubit.dart';
import 'mirador_feature.dart';
import 'tabs.dart';

class MiradorShell extends StatefulWidget {
  const MiradorShell({required this.features, super.key});

  final List<MiradorFeature> features;

  @override
  State<MiradorShell> createState() => _MiradorShellState();
}

const _topBarMaxTextScale = 1.3;
const _tabLabelMaxTextScale = 1.0;

class _MiradorShellState extends State<MiradorShell> {
  MiradorTab _tab = MiradorTab.hoy;

  MiradorFeature? _featureFor(MiradorTab tab) {
    for (final feature in widget.features) {
      if (feature.tab == tab) return feature;
    }
    return null;
  }

  @override
  void initState() {
    super.initState();
    final inicial = context.read<EnlacesCubit>().state;
    if (inicial != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _abrir(inicial);
      });
    }
  }

  void _abrir(EnlaceEntrante? entrante) {
    if (entrante == null) return;
    for (final feature in widget.features) {
      if (!feature.abrir(entrante.link)) continue;
      Navigator.of(context).popUntil((route) => route.isFirst);
      final tab = feature.tab;
      if (tab != null) setState(() => _tab = tab);
      return;
    }
  }

  String _spoken(MiradorTab tab) =>
      _featureFor(tab)?.spoken(context) ?? ajustesSpoken;

  void _select(int index) {
    final tab = MiradorTab.values[index];
    if (tab == _tab) return;
    setState(() => _tab = tab);
    context.read<IAnalyticsService>().capture(
      'tab_opened',
      properties: {'tab': tab.name},
    );
    final readAloud = context.read<ReadAloudCubit>();
    if (context.read<SettingsCubit>().state.autoRead) {
      readAloud.read(_spoken(tab));
    } else if (readAloud.state != null) {
      readAloud.stop();
    }
  }

  void _toggleListen() {
    final readAloud = context.read<ReadAloudCubit>();
    readAloud.state == null ? readAloud.read(_spoken(_tab)) : readAloud.stop();
  }

  Future<void> _open(Widget screen) async {
    await context.read<ReadAloudCubit>().stop();
    if (!mounted) return;
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => screen));
  }

  @override
  Widget build(BuildContext context) {
    final speaking = context.watch<ReadAloudCubit>().state;
    final quejas = context.watch<MisQuejasCubit>().state;
    final avisosUnread = construirAvisos(
      recordatorios: context.watch<RecordatoriosCubit>().state.items,
      quejas: quejas.items,
      hoy: quejas.hoy,
    ).hayUrgentes;
    return BlocListener<EnlacesCubit, EnlaceEntrante?>(
      listener: (_, entrante) => _abrir(entrante),
      child: Scaffold(
        body: Column(
          children: [
            MediaQuery.withClampedTextScaling(
              maxScaleFactor: _topBarMaxTextScale,
              child: MiradorTopBar(
                listening: speaking != null,
                onListen: _toggleListen,
                avisosUnread: avisosUnread,
                avisosLabel: avisosUnread
                    ? 'Avisos, tienes pendientes'
                    : 'Avisos',
                onAvisos: () => _open(const AvisosScreen()),
              ),
            ),
            Expanded(
              child:
                  _featureFor(_tab)?.screen() ??
                  const AjustesScreen(
                    key: ValueKey('screen-ajustes'),
                    enTab: true,
                  ),
            ),
            if (speaking != null) _Caption(text: speaking),
          ],
        ),
        bottomNavigationBar: MediaQuery.withClampedTextScaling(
          maxScaleFactor: _tabLabelMaxTextScale,
          child: MiradorTabBar(
            selectedIndex: _tab.index,
            onSelected: _select,
            items: [
              for (final t in MiradorTab.values)
                MiradorTabItem(label: t.label, icon: t.icon),
            ],
          ),
        ),
      ),
    );
  }
}

class _Caption extends StatelessWidget {
  const _Caption({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: context.ck.surfaceSunken,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  text,
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonalIcon(
                style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                onPressed: () => context.read<ReadAloudCubit>().stop(),
                icon: const Icon(CkIcons.close),
                label: const Text('Parar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
