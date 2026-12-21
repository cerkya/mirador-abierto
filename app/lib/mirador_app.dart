import 'package:core/core.dart';
import 'package:core_ui/core_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'src/analitica/analitica_cubit.dart';
import 'src/compartir/card_sharer.dart';
import 'src/empresas/revisar_screen.dart';
import 'src/paraderos/device_location.dart';
import 'src/read_aloud/read_aloud_cubit.dart';
import 'src/read_aloud/speaker.dart';
import 'src/settings/movilidad_screen.dart';
import 'src/settings/municipio.dart';
import 'src/settings/municipio_cercano.dart';
import 'src/settings/settings.dart';
import 'src/settings/settings_cubit.dart';
import 'src/shell/enlaces_cubit.dart';
import 'src/shell/mirador_feature.dart';
import 'src/shell/mirador_shell.dart';
import 'src/ui/mirador_theme.dart';

class MiradorApp extends StatefulWidget {
  const MiradorApp({
    required this.settings,
    required this.speaker,
    required this.features,
    required this.analytics,
    this.openUrl = ckLaunchUrl,
    this.cardSharer = const SystemCardSharer(),
    this.initialRoute,
    this.location = const GeolocatorDeviceLocation(),
    this.municipios,
    super.key,
  });

  final SettingsCubit settings;
  final Speaker speaker;
  final List<MiradorFeature> features;
  final ConsentGatedAnalyticsService analytics;
  final UrlOpener openUrl;
  final CardSharer cardSharer;

  /// The link that started the app; the platform's when null.
  final String? initialRoute;

  /// Where the town picker asks for the phone's location.
  final DeviceLocation location;

  /// The list of towns; the app asset when null.
  final MunicipiosCatalog? municipios;

  @override
  State<MiradorApp> createState() => _MiradorAppState();
}

class _MiradorAppState extends State<MiradorApp> with WidgetsBindingObserver {
  late final _readAloud = ReadAloudCubit(widget.speaker);
  late final _analitica = AnaliticaCubit(widget.analytics);
  final _enlaces = EnlacesCubit();
  late final MunicipiosCatalog _municipios =
      widget.municipios ?? AssetMunicipiosCatalog(rootBundle);
  late final _cercano = MunicipioCercanoCubit(_municipios, widget.location);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _enlaces.recibir(
      widget.initialRoute ??
          WidgetsBinding.instance.platformDispatcher.defaultRouteName,
    );
  }

  @override
  Future<bool> didPushRouteInformation(RouteInformation routeInformation) {
    _enlaces.recibir(routeInformation.uri.toString());
    return SynchronousFuture(true);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _enlaces.close();
    _readAloud.close();
    _analitica.close();
    _cercano.close();
    for (final feature in widget.features) {
      feature.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MultiRepositoryProvider(
      providers: [
        RepositoryProvider<UrlOpener>.value(value: widget.openUrl),
        RepositoryProvider<IAnalyticsService>.value(value: widget.analytics),
        RepositoryProvider<CardSharer>.value(value: widget.cardSharer),
        RepositoryProvider<DeviceLocation>.value(value: widget.location),
        RepositoryProvider<MunicipiosCatalog>.value(value: _municipios),
      ],
      child: MultiBlocProvider(
        providers: [
          BlocProvider.value(value: widget.settings),
          BlocProvider.value(value: _readAloud),
          BlocProvider.value(value: _analitica),
          BlocProvider.value(value: _enlaces),
          BlocProvider.value(value: _cercano),
          for (final feature in widget.features) ...feature.providers(),
        ],
        child: BlocBuilder<SettingsCubit, SettingsState>(
          builder: (context, settings) => MaterialApp(
            title: 'Mirador',
            debugShowCheckedModeBanner: false,
            theme: MiradorTheme.light,
            darkTheme: MiradorTheme.dark,
            themeMode: settings.theme.mode,
            locale: const Locale('es'),
            supportedLocales: const [Locale('es')],
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            builder: (context, child) {
              final factor = settings.textSize.factor;
              if (factor == null) return child!;
              return MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(factor)),
                child: child!,
              );
            },
            onGenerateRoute: (_) => null,
            onGenerateInitialRoutes: (_) => [
              MaterialPageRoute<void>(
                settings: const RouteSettings(name: Navigator.defaultRouteName),
                builder: (_) => _Entrada(features: widget.features),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Entrada extends StatelessWidget {
  const _Entrada({required this.features});

  final List<MiradorFeature> features;

  @override
  Widget build(BuildContext context) {
    final primeraVez = context.select<SettingsCubit, bool>(
      (c) => c.state.loaded && !c.state.respondioMovilidad,
    );
    if (primeraVez) return const MovilidadScreen();
    return MiradorShell(features: features);
  }
}
