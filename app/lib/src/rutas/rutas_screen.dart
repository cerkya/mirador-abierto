import 'dart:async';

import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../hoy/hoy_copy.dart';
import '../paraderos/paradero.dart';
import '../paraderos/paraderos_cubit.dart';
import '../paraderos/paraderos_state.dart';
import '../paraderos/tictac.dart';
import '../paraderos/tipo_pill.dart';
import '../read_aloud/read_aloud_cubit.dart';
import '../ui/mirador_card.dart';
import '../ui/mirador_header.dart';
import '../ui/mirador_tokens.dart';
import 'rutas_copy.dart';
import 'rutas_cubit.dart';
import 'rutas_resultados.dart';
import 'rutas_state.dart';
import 'rutas_vista.dart';

/// What Escuchar reads for the planner as it is now: the state on screen,
/// and for results the first option step by step.
String rutasHablado(
  RutasState state,
  List<OpcionVista> vistas,
  ParaderosState moverme,
) {
  final desde = desdeHablado(state);
  final hasta = hastaHablado(state);
  final extremos = hasta == null
      ? '$rutasDesde $desde.'
      : '$rutasDesde $desde, hasta $hasta.';
  if (state.editando != null) {
    final texto = state.texto.trim();
    final ubicacion = state.editando == RutasCampo.desde
        ? _ubicacionMensaje(moverme)
        : null;
    final lista = texto.isEmpty
        ? rutasBuscarVacioDe(state.sitios).join(' ')
        : state.encontrados.isEmpty
        ? rutasSinCoincidencia(texto, state.sitios)
        : '${rutasResultados(state.encontrados.length)}. '
              '${[for (final l in state.encontrados) _frase(lugarHablado(l))].join(' ')}';
    return [dondeVas, extremos, ?ubicacion, lista].join(' ');
  }
  final cuerpo = switch (state.paso) {
    RutasPaso.inicio => rutasBuscarVacioDe(state.sitios).join(' '),
    RutasPaso.cargando => rutasCargando,
    RutasPaso.listo =>
      vistas.isEmpty ? rutasNingunaAlcanzable : opcionLeida(vistas.first),
    RutasPaso.mismoParadero => rutasMismoParaderoDe(state),
    RutasPaso.sinRuta => rutasSinRutaDe(state),
    RutasPaso.sinServicio => rutasSinServicio,
    RutasPaso.aPie => rutasAPieDe(state),
    RutasPaso.fueraDeCobertura => rutasFueraDe(state),
    RutasPaso.offline => rutasOffline,
    RutasPaso.error => rutasError,
  };
  return '$extremos $cuerpo';
}

String _frase(String texto) => texto.endsWith('.') ? texto : '$texto.';

/// The «Desde» stop as it is read, with «El paradero más cercano a ti» when
/// it came from the phone's location, or «{lugar}, paradero {stop}» for a
/// sitio.
String desdeHablado(RutasState state) => switch (state.desde) {
  null => rutasEligeDesde,
  final d when state.persona != null =>
    '${d.nombre}, ${rutasMasCercano.toLowerCase()}',
  final d => extremoHablado(d, state.desdeSitio),
};

/// The «Hasta» stop as it is read, «{lugar}, paradero {stop}» for a sitio,
/// or null while there is none.
String? hastaHablado(RutasState state) => switch (state.hasta) {
  null => null,
  final h => extremoHablado(h, state.hastaSitio),
};

String? _ubicacionMensaje(ParaderosState moverme) => switch (moverme.status) {
  ParaderosStatus.locating => rutasBuscandoUbicacion,
  ParaderosStatus.outOfCoverage => rutasFueraPersona,
  ParaderosStatus.typing => switch (ubicacionProblemaDe(moverme.why)) {
    final UbicacionProblema p => ubicacionMensaje(p),
    null => null,
  },
  _ => null,
};

/// The planner's top bar stops growing here, as the shell's does.
const rutasBarraEscalaMaxima = 1.3;

/// The «¿A dónde vas?» planner, pushed over the tabs.
class RutasScreen extends StatefulWidget {
  const RutasScreen({super.key});

  @override
  State<RutasScreen> createState() => _RutasScreenState();
}

class _RutasScreenState extends State<RutasScreen> {
  final _controller = TextEditingController();
  late final ReadAloudCubit _lectura;
  late final RutasCubit _rutas;

  @override
  void initState() {
    super.initState();
    _lectura = context.read<ReadAloudCubit>();
    _rutas = context.read<RutasCubit>();
  }

  @override
  void dispose() {
    _controller.dispose();
    if (_lectura.state != null) unawaited(Future.microtask(_lectura.stop));
    super.dispose();
  }

  void _escuchar() {
    if (_lectura.state != null) {
      _lectura.stop();
      return;
    }
    _lectura.read(
      rutasHablado(
        _rutas.state,
        _rutas.alcanzables(),
        context.read<ParaderosCubit>().state,
      ),
    );
  }

  void _borrar() {
    _controller.clear();
    _rutas.escribir('');
  }

  void _alVolver(bool didPop) {
    if (_lectura.state != null) _lectura.stop();
    if (!didPop) _rutas.cancelarEdicion();
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<RutasCubit, RutasState>(
      listenWhen: (a, b) => a.editando != b.editando,
      listener: (_, _) => _controller.clear(),
      builder: (context, state) => PopScope(
        canPop: state.editando == null || state.paso == RutasPaso.inicio,
        onPopInvokedWithResult: (didPop, _) => _alVolver(didPop),
        child: Scaffold(
          body: SafeArea(
            child: Tictac(
              onTick: _rutas.revisarReloj,
              onResume: () => _rutas.revisarReloj(alVolver: true),
              builder: (context) => ListView(
                key: const ValueKey('screen-rutas'),
                padding: const EdgeInsets.fromLTRB(
                  miradorGutter,
                  4,
                  miradorGutter,
                  32,
                ),
                children: [
                  _Barra(onEscuchar: _escuchar),
                  const SizedBox(height: 8),
                  _Extremos(
                    state: state,
                    controller: _controller,
                    onBorrar: _borrar,
                  ),
                  const SizedBox(height: 16),
                  if (state.editando != null)
                    _Busqueda(state: state)
                  else
                    _Plan(state: state),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Barra extends StatelessWidget {
  const _Barra({required this.onEscuchar});

  final VoidCallback onEscuchar;

  @override
  Widget build(BuildContext context) {
    final ink = context.ck.textPrimary;
    final leyendo = context.select<ReadAloudCubit, bool>(
      (c) => c.state != null,
    );
    final texto = leyendo ? rutasParar : rutasEscuchar;
    final barra = Row(
      children: [
        const BackButton(),
        const Spacer(),
        Semantics(
          button: true,
          toggled: leyendo,
          label: texto,
          onTap: onEscuchar,
          excludeSemantics: true,
          child: InkWell(
            key: const ValueKey('rutas-escuchar'),
            onTap: onEscuchar,
            borderRadius: BorderRadius.circular(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48, minWidth: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      leyendo ? CkIcons.stop : CkIcons.play,
                      size: 18,
                      color: ink,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      texto,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w500,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: rutasBarraEscalaMaxima,
      child: barra,
    );
  }
}

class _Extremos extends StatelessWidget {
  const _Extremos({
    required this.state,
    required this.controller,
    required this.onBorrar,
  });

  final RutasState state;
  final TextEditingController controller;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RutasCubit>();
    final puedeCambiar = state.desde != null || state.hasta != null;
    final ck = context.ck;
    return MiradorCard(
      radius: 28,
      padding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _Extremo(
                  campo: RutasCampo.desde,
                  state: state,
                  controller: controller,
                  onBorrar: onBorrar,
                ),
                Divider(height: 1, color: context.mirador.hairline),
                _Extremo(
                  campo: RutasCampo.hasta,
                  state: state,
                  controller: controller,
                  onBorrar: onBorrar,
                ),
              ],
            ),
          ),
          IconButton(
            key: const ValueKey('rutas-intercambiar'),
            tooltip: rutasIntercambiar,
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: puedeCambiar ? cubit.intercambiar : null,
            icon: Icon(
              CkIcons.swapVertical,
              color: puedeCambiar ? ck.textPrimary : ck.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _Extremo extends StatelessWidget {
  const _Extremo({
    required this.campo,
    required this.state,
    required this.controller,
    required this.onBorrar,
  });

  final RutasCampo campo;
  final RutasState state;
  final TextEditingController controller;
  final VoidCallback onBorrar;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final cubit = context.read<RutasCubit>();
    final esDesde = campo == RutasCampo.desde;
    final etiqueta = esDesde ? rutasDesde : rutasHasta;
    final lugar = esDesde ? state.desde : state.hasta;
    final sitio = esDesde ? state.desdeSitio : state.hastaSitio;
    final grande = textoGrande(context);
    final label = Text(
      etiqueta,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: ck.textSecondary,
      ),
    );
    final pista = esDesde && state.desde == null
        ? rutasEligeDesde
        : dondeVasCampo;
    final Widget valor;
    if (state.editando == campo) {
      valor = Semantics(
        label: etiqueta,
        child: CkInput(
          key: ValueKey('rutas-campo-${campo.name}'),
          controller: controller,
          autofocus: true,
          placeholder: grande ? null : pista,
          textInputAction: TextInputAction.search,
          onChanged: cubit.escribir,
          suffix: state.texto.isEmpty
              ? null
              : IconButton(
                  tooltip: rutasBorrarTexto,
                  onPressed: onBorrar,
                  icon: Icon(CkIcons.close, size: 20, color: ck.textMuted),
                ),
        ),
      );
    } else {
      final vacio = esDesde ? rutasEligeDesde : dondeVasCampo;
      final nombre = Text(
        sitio?.nombre ?? lugar?.nombre ?? vacio,
        style: TextStyle(
          fontSize: 17,
          fontWeight: lugar == null ? FontWeight.w400 : FontWeight.w500,
          color: lugar != null
              ? ck.textPrimary
              : esDesde
              ? context.mirador.link
              : ck.textMuted,
        ),
      );
      final debajo = lugar == null
          ? null
          : sitio != null
          ? paraderoDeSitio(lugar)
          : esDesde && state.persona != null
          ? rutasMasCercano
          : null;
      valor = debajo == null
          ? nombre
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                nombre,
                Text(
                  debajo,
                  style: TextStyle(fontSize: 14, color: ck.textSecondary),
                ),
              ],
            );
    }
    final fila = grande || state.editando == campo
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              label,
              const SizedBox(height: 4),
              if (grande && state.editando == campo && state.texto.isEmpty) ...[
                Text(
                  pista,
                  style: TextStyle(fontSize: 15, color: ck.textMuted),
                ),
                const SizedBox(height: 6),
              ],
              valor,
            ],
          )
        : Row(
            children: [
              SizedBox(width: 64, child: label),
              Expanded(child: valor),
            ],
          );
    final contenido = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Align(alignment: Alignment.centerLeft, child: fila),
      ),
    );
    if (state.editando == campo) return contenido;
    return Semantics(
      container: true,
      button: true,
      onTap: () => cubit.editar(campo),
      label:
          '$etiqueta, ${esDesde ? desdeHablado(state) : hastaHablado(state) ?? dondeVasCampo}',
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('rutas-fila-${campo.name}'),
        onTap: () => cubit.editar(campo),
        child: contenido,
      ),
    );
  }
}

class _Busqueda extends StatelessWidget {
  const _Busqueda({required this.state});

  final RutasState state;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final cubit = context.read<RutasCubit>();
    final texto = state.texto.trim();
    final suave = TextStyle(fontSize: 15, height: 1.4, color: ck.textSecondary);
    final recientes = state.editando == RutasCampo.hasta
        ? state.recientes
        : const <LugarEncontrado>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (texto.isEmpty) ...[
          Text(rutasPrivacidad, style: suave),
          const SizedBox(height: 16),
        ],
        if (state.editando == RutasCampo.desde && texto.isEmpty) ...[
          const _UsarUbicacion(),
          const SizedBox(height: 16),
        ],
        if (texto.isEmpty) ...[
          for (final (i, ayuda) in rutasBuscarVacioDe(
            state.sitios,
          ).indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            Text(
              ayuda,
              style: TextStyle(
                fontSize: 16,
                height: 1.4,
                color: ck.textPrimary,
              ),
            ),
          ],
          if (recientes.isNotEmpty) ...[
            const SizedBox(height: 20),
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    rutasRecientes,
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: ck.textPrimary,
                    ),
                  ),
                ),
                TextButton(
                  style: TextButton.styleFrom(
                    minimumSize: const Size(48, 48),
                    foregroundColor: context.mirador.link,
                  ),
                  onPressed: cubit.borrarRecientes,
                  child: const Text(rutasBorrarRecientes),
                ),
              ],
            ),
            const SizedBox(height: 4),
            _Lugares(lugares: recientes),
            if (recientes.any((l) => l.sitio != null)) const _Atribucion(),
          ],
        ] else if (state.encontrados.isEmpty)
          Semantics(
            liveRegion: true,
            child: Text(
              rutasSinCoincidencia(texto, state.sitios),
              style: TextStyle(
                fontSize: 17,
                height: 1.35,
                color: ck.textPrimary,
              ),
            ),
          )
        else ...[
          Semantics(
            container: true,
            liveRegion: true,
            label: rutasResultados(state.encontrados.length),
            child: _Lugares(lugares: state.encontrados),
          ),
          if (state.encontrados.any((l) => l.sitio != null))
            const _Atribucion(),
        ],
      ],
    );
  }
}

class _Lugares extends StatelessWidget {
  const _Lugares({required this.lugares});

  final List<LugarEncontrado> lugares;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RutasCubit>();
    return MiradorCard(
      child: Column(
        children: [
          for (var i = 0; i < lugares.length; i++) ...[
            if (i > 0)
              Divider(height: 1, indent: 16, color: context.mirador.hairline),
            _LugarFila(
              lugar: lugares[i],
              onTap: () =>
                  cubit.elegir(lugares[i].paradero, sitio: lugares[i].sitio),
            ),
          ],
        ],
      ),
    );
  }
}

class _LugarFila extends StatelessWidget {
  const _LugarFila({required this.lugar, required this.onTap});

  final LugarEncontrado lugar;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final p = lugar.paradero;
    final sitio = lugar.sitio;
    final detalle = sitio != null
        ? sitioDetalle(sitio, lugar)
        : [
            if (p.direccion case final String d)
              d.replaceAllMapped(
                RegExp(r'(\S) (?=\d)'),
                (m) => '${m[1]}\u00A0',
              ),
            if (lugar.cuantos > 1) paraderosGemelos(lugar.cuantos),
          ].join('\u00A0· ');
    return Semantics(
      container: true,
      button: true,
      label: lugarHablado(lugar),
      onTap: onTap,
      excludeSemantics: true,
      child: InkWell(
        key: ValueKey('rutas-lugar-${lugar.sitio?.id ?? p.id}'),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: Row(
              children: [
                if (sitio != null)
                  _SitioMarca(key: ValueKey('rutas-sitio-marca-${sitio.id}'))
                else
                  TipoPill(tipo: p.tipo),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        sitio?.nombre ?? p.nombre,
                        style: TextStyle(
                          fontSize: 17,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: ck.textPrimary,
                        ),
                      ),
                      if (detalle.isNotEmpty)
                        Text(
                          detalle,
                          style: TextStyle(
                            fontSize: 15,
                            height: 1.35,
                            color: ck.textSecondary,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _SitioMarca extends StatelessWidget {
  const _SitioMarca({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 44,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: context.mirador.soft,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(CkIcons.location, size: 20, color: context.ck.textPrimary),
    );
  }
}

class _Atribucion extends StatelessWidget {
  const _Atribucion();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Text(
        rutasAtribucionLugares,
        style: TextStyle(
          fontSize: 14,
          height: 1.35,
          color: context.ck.textSecondary,
        ),
      ),
    );
  }
}

class _UsarUbicacion extends StatelessWidget {
  const _UsarUbicacion();

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final link = context.mirador.link;
    final cubit = context.read<RutasCubit>();
    final moverme = context.watch<ParaderosCubit>().state;
    final mensaje = _ubicacionMensaje(moverme);
    final paraSiempre =
        moverme.status == ParaderosStatus.typing &&
        ubicacionProblemaDe(moverme.why) == UbicacionProblema.denegadaSiempre;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MiradorCard(
          onTap: cubit.usarMiUbicacion,
          semanticLabel: rutasUsarUbicacion,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Icon(CkIcons.myLocation, color: link),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ExcludeSemantics(
                      child: Text(
                        rutasUsarUbicacion,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w600,
                          color: link,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (mensaje != null) ...[
          const SizedBox(height: 12),
          Semantics(
            liveRegion: true,
            child: Text(
              mensaje,
              key: const ValueKey('rutas-ubicacion-mensaje'),
              style: TextStyle(
                fontSize: 16,
                height: 1.4,
                color: ck.textPrimary,
              ),
            ),
          ),
        ],
        if (paraSiempre) ...[
          const SizedBox(height: 12),
          CkButton(
            label: rutasAbrirAjustes,
            icon: CkIcons.settings,
            variant: CkButtonVariant.secondary,
            fullWidth: true,
            onPressed: cubit.abrirAjustes,
          ),
        ],
      ],
    );
  }
}

class _Plan extends StatelessWidget {
  const _Plan({required this.state});

  final RutasState state;

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<RutasCubit>();
    switch (state.paso) {
      case RutasPaso.inicio:
        return const SizedBox.shrink();
      case RutasPaso.cargando:
        return const _Cargando();
      case RutasPaso.listo:
        final vistas = cubit.alcanzables();
        if (vistas.isEmpty) {
          return _Aviso(
            rutasNingunaAlcanzable,
            accion: rutasReintentar,
            icon: CkIcons.refresh,
            onPressed: cubit.reintentar,
          );
        }
        return RutasResultados(vistas: vistas, ahora: cubit.now());
      case RutasPaso.mismoParadero:
        return _Aviso(rutasMismoParaderoDe(state));
      case RutasPaso.sinRuta:
        return _Aviso(
          rutasSinRutaDe(state),
          accion: rutasCambiarDestino,
          onPressed: cubit.cambiarDestino,
        );
      case RutasPaso.sinServicio:
        return _Aviso(
          rutasSinServicio,
          accion: rutasCambiarDestino,
          onPressed: cubit.cambiarDestino,
        );
      case RutasPaso.aPie:
        return _Aviso(rutasAPieDe(state), icon: CkIcons.directionsWalk);
      case RutasPaso.fueraDeCobertura:
        return _Aviso(
          rutasFueraDe(state),
          accion: rutasCambiarDestino,
          onPressed: cubit.cambiarDestino,
        );
      case RutasPaso.offline:
        return _Aviso(
          rutasOffline,
          accion: rutasReintentar,
          icon: CkIcons.refresh,
          onPressed: cubit.reintentar,
        );
      case RutasPaso.error:
        return _Aviso(
          rutasError,
          accion: rutasReintentar,
          icon: CkIcons.refresh,
          onPressed: cubit.reintentar,
        );
    }
  }
}

class _Aviso extends StatelessWidget {
  const _Aviso(this.mensaje, {this.accion, this.icon, this.onPressed});

  final String mensaje;
  final String? accion;
  final IconData? icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final texto = Text(
      mensaje,
      style: TextStyle(fontSize: 17, height: 1.35, color: ck.textPrimary),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: accion == null && icon != null
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, color: context.mirador.link),
                    const SizedBox(width: 10),
                    Expanded(child: texto),
                  ],
                )
              : texto,
        ),
        if (accion != null) ...[
          const SizedBox(height: 16),
          CkButton(
            label: accion!,
            icon: icon,
            fullWidth: true,
            onPressed: onPressed,
          ),
        ],
      ],
    );
  }
}

class _Cargando extends StatelessWidget {
  const _Cargando();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: Text(
            rutasCargando,
            style: TextStyle(fontSize: 17, color: context.ck.textPrimary),
          ),
        ),
        const SizedBox(height: 12),
        const CkSkeletonGroup(
          child: MiradorCard(
            key: ValueKey('rutas-cargando'),
            radius: 28,
            padding: EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                CkSkeletonBox(height: 14, width: 96),
                SizedBox(height: 10),
                CkSkeletonBox(height: 44, width: 120),
                SizedBox(height: 10),
                CkSkeletonBox(height: 16),
                SizedBox(height: 8),
                CkSkeletonBox(height: 16, width: 200),
                SizedBox(height: 22),
                CkSkeletonBox(height: 18),
                SizedBox(height: 18),
                CkSkeletonBox(height: 18),
                SizedBox(height: 18),
                CkSkeletonBox(height: 18, width: 220),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
