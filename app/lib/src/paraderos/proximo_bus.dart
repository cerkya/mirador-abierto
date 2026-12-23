import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/horario_tag.dart';
import '../ui/mirador_tokens.dart';
import 'buses_models.dart';
import 'llegadas_models.dart';
import 'salidas_models.dart';

const _despuesMaximo = 5;
const _tarde = Duration(minutes: 10);
const _temprano = Duration(minutes: 3);
const _nodeY = 12.0;
const _railWidth = 32.0;

String _grupo(PrimerBus b) => '${b.ruta}|${b.hacia}';

/// The next buses from the nearest stops. With [enVivo] the big minutes are
/// that live arrival, marked «En vivo», and its chip comes first, selected.
/// A tap on another route shows that route's timetable, and a tap on the
/// live chip brings the live arrival back. While it shows, [onVerDondeVa],
/// when given, is offered as «Ver dónde va» for its route; once [mapa] is
/// open it sits right under that button, which turns into «Ocultar mapa».
class ProximoBusPanel extends StatefulWidget {
  const ProximoBusPanel({
    required this.buses,
    required this.ahora,
    this.enVivo,
    this.onVerDondeVa,
    this.mapa,
    this.onOcultarMapa,
    super.key,
  });

  final List<PrimerBus> buses;
  final DateTime ahora;
  final BusEnVivo? enVivo;

  /// Opens the map of the live route's buses, given its route code.
  final ValueChanged<String>? onVerDondeVa;

  /// The open map of the live route's buses, or null when it is closed.
  final Widget? mapa;

  /// Closes the map of a route's buses, open here or anywhere else; a tap on
  /// a timetable route calls it too.
  final VoidCallback? onOcultarMapa;

  @override
  State<ProximoBusPanel> createState() => _ProximoBusPanelState();
}

class _ProximoBusPanelState extends State<ProximoBusPanel> {
  String? _picked;

  BusEnVivo? get _vivo {
    final vivo = widget.enVivo;
    return vivo != null && vivo.alcanzable ? vivo : null;
  }

  List<PrimerBus> get _porRuta {
    final vivo = _vivo?.llegada;
    final seen = {if (vivo != null) '${vivo.ruta}|${vivo.hacia}'};
    return [
      for (final b in widget.buses)
        if (seen.add(_grupo(b))) b,
    ];
  }

  void _pick(PrimerBus bus) {
    setState(() => _picked = _grupo(bus));
    widget.onOcultarMapa?.call();
  }

  void _verDondeVa(ValueChanged<String> ver, String ruta) {
    setState(() => _picked = null);
    ver(ruta);
  }

  void _volverAlVivo() => setState(() => _picked = null);

  PrimerBus? _reemplazado(BusEnVivo vivo) {
    final llega = vivo.llegada.llega;
    final candidatos = widget.buses.where(
      (b) =>
          b.parada.id == vivo.parada.id &&
          b.ruta == vivo.llegada.ruta &&
          b.hacia == vivo.llegada.hacia &&
          !b.hora.isBefore(llega.subtract(_tarde)) &&
          !b.hora.isAfter(llega.add(_temprano)),
    );
    Duration distancia(PrimerBus b) => b.hora.difference(llega).abs();
    return candidatos.fold<PrimerBus?>(
      null,
      (mejor, b) =>
          mejor == null || distancia(b) < distancia(mejor) ? b : mejor,
    );
  }

  PrimerBus _desdeVivo(BusEnVivo vivo) {
    final llegada = vivo.llegada;
    final horario = widget.buses
        .where((b) => b.ruta == llegada.ruta && b.hacia == llegada.hacia)
        .firstOrNull;
    return PrimerBus(
      ruta: llegada.ruta,
      hacia: llegada.hacia,
      hora: llegada.llega,
      parada: vivo.parada,
      minutosCaminando: vivo.minutosCaminando,
      anteriores: horario?.anteriores ?? const [],
    );
  }

  @override
  Widget build(BuildContext context) {
    final rutas = _porRuta;
    final enVivo = _vivo;
    final elegida = rutas.where((b) => _grupo(b) == _picked).firstOrNull;
    final vivo = elegida == null ? enVivo : null;
    final elegido = vivo == null
        ? elegida ?? rutas.firstOrNull
        : _desdeVivo(vivo);
    if (elegido == null) return const SizedBox.shrink();
    final reemplazado = vivo == null ? elegido : _reemplazado(vivo);
    final despues = [
      for (final b in widget.buses)
        if (b != reemplazado) b,
    ].take(_despuesMaximo).toList();
    final caminando = elegido.minutosCaminando;
    final ck = context.ck;
    final minutos =
        vivo?.llegada.minutos ?? minutosHasta(elegido.hora, widget.ahora);
    final salida = switch ((caminando, vivo)) {
      (null, _) => null,
      (final caminando?, null) => elegido.hora.subtract(
        Duration(minutes: caminando),
      ),
      (final caminando?, _) => widget.ahora.add(
        Duration(minutes: minutos - caminando),
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              if (enVivo != null) ...[
                _RutaChip(
                  key: const ValueKey('chip-en-vivo'),
                  ruta: enVivo.llegada.ruta,
                  texto: '${enVivo.llegada.minutos} min · $llegadasEnVivo',
                  dicho:
                      '${enVivo.llegada.ruta} hacia ${enVivo.llegada.hacia}, '
                      'en ${enVivo.llegada.minutos} minutos, en vivo',
                  selected: vivo != null,
                  onTap: _volverAlVivo,
                ),
                const SizedBox(width: 8),
              ],
              for (final b in rutas) ...[
                _RutaChip(
                  key: ValueKey('chip-${b.ruta}-${b.hacia}'),
                  ruta: b.ruta,
                  texto: '${minutosHasta(b.hora, widget.ahora)} min',
                  dicho:
                      '${b.ruta} hacia ${b.hacia}, en '
                      '${minutosHasta(b.hora, widget.ahora)} minutos, '
                      'según horario',
                  selected: vivo == null && _grupo(b) == _grupo(elegido),
                  onTap: () => _pick(b),
                ),
                const SizedBox(width: 8),
              ],
            ],
          ),
        ),
        const SizedBox(height: 22),
        _Rail(bus: elegido, minutos: minutos, enVivo: vivo != null),
        const SizedBox(height: 22),
        if (salida != null || vivo != null) ...[
          Text.rich(
            TextSpan(
              style: TextStyle(
                fontSize: 15,
                height: 1.45,
                color: ck.textSecondary,
              ),
              children: [
                TextSpan(
                  text: '${elegido.ruta} ',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: ck.textPrimary,
                  ),
                ),
                if (salida == null)
                  TextSpan(text: 'hacia ${elegido.hacia}.')
                else ...[
                  TextSpan(text: 'hacia ${elegido.hacia}. Sal a las '),
                  TextSpan(
                    text: horaCorta(salida),
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: ck.textPrimary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (vivo == null) const SizedBox(height: 4),
        ],
        if (vivo == null)
          Text(
            salidasHorarioNote,
            style: TextStyle(
              fontSize: 15,
              height: 1.45,
              color: ck.textSecondary,
            ),
          ),
        if ((vivo, widget.onVerDondeVa) case (final vivo?, final ver?)) ...[
          const SizedBox(height: 16),
          if (widget.mapa case final mapa?) ...[
            CkButton(
              label: busesOcultar,
              icon: CkIcons.close,
              variant: CkButtonVariant.secondary,
              fullWidth: true,
              onPressed: widget.onOcultarMapa,
            ),
            const SizedBox(height: 12),
            mapa,
          ] else
            CkButton(
              label: busesVerDondeVa,
              icon: CkIcons.map,
              variant: CkButtonVariant.secondary,
              fullWidth: true,
              onPressed: () => _verDondeVa(ver, vivo.llegada.ruta),
            ),
        ],
        if (despues.isNotEmpty) ...[
          const SizedBox(height: 22),
          _Despues(buses: despues, horario: vivo != null),
        ],
      ],
    );
  }
}

class _RutaChip extends StatelessWidget {
  const _RutaChip({
    required this.ruta,
    required this.texto,
    required this.dicho,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String ruta;
  final String texto;
  final String dicho;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mirador;
    final fill = selected ? tokens.chosen : Colors.transparent;
    final ink = selected ? tokens.onChosen : context.ck.textPrimary;
    return Semantics(
      button: true,
      selected: selected,
      label: dicho,
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.fromLTRB(8, 0, 14, 0),
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(MiradorTokens.pillRadius),
            border: Border.all(
              color: selected ? tokens.chosen : context.ck.controlBorder,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                decoration: BoxDecoration(
                  color: tokens.routePill,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  ruta,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: tokens.onRoutePill,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                texto,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.bus, required this.minutos, required this.enVivo});

  final PrimerBus bus;
  final int minutos;
  final bool enVivo;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final labels = [
      for (var i = 0; i < bus.anteriores.length; i++)
        ('rail-stop-previa-$i', bus.anteriores[i]),
    ];
    final count = labels.length + 1;
    return Column(
      children: [
        for (var i = 0; i < count; i++)
          _RailRow(
            key: ValueKey(i == count - 1 ? 'rail-stop-tu' : labels[i].$1),
            index: i,
            count: count,
            child: i == count - 1
                ? _TuStop(bus: bus, minutos: minutos, enVivo: enVivo)
                : Padding(
                    padding: const EdgeInsets.only(top: 2, bottom: 12),
                    child: Text(
                      labels[i].$2,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.3,
                        color: ck.textSecondary,
                      ),
                    ),
                  ),
          ),
      ],
    );
  }
}

class _TuStop extends StatelessWidget {
  const _TuStop({
    required this.bus,
    required this.minutos,
    required this.enVivo,
  });

  final PrimerBus bus;
  final int minutos;
  final bool enVivo;

  String get _dicho {
    final tu = 'Tú, ${bus.parada.nombre}.';
    if (!enVivo) return '$tu Sale en $minutos minutos. Es un horario.';
    final cuando = switch (minutos) {
      0 => 'está llegando',
      1 => 'llega en 1 minuto',
      _ => 'llega en $minutos minutos',
    };
    return '$tu ${bus.ruta} hacia ${bus.hacia} $cuando. $llegadasEnVivo.';
  }

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    return Semantics(
      container: true,
      label: _dicho,
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Tú, ${bus.parada.nombre}',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: context.mirador.link,
              ),
            ),
            Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              runSpacing: 4,
              children: [
                Text(
                  '$minutos',
                  key: const ValueKey('proximo-minutos'),
                  style: TextStyle(
                    fontSize: 56,
                    height: 1.1,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -2.5,
                    fontFeatures: const [FontFeature.tabularFigures()],
                    color: ck.textPrimary,
                  ),
                ),
                Text(
                  'min',
                  style: TextStyle(fontSize: 18, color: ck.textPrimary),
                ),
                if (enVivo)
                  const HorarioTag(
                    key: ValueKey('proximo-en-vivo'),
                    label: llegadasEnVivo,
                  )
                else
                  const HorarioTag(),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RailRow extends StatelessWidget {
  const _RailRow({
    required this.index,
    required this.count,
    required this.child,
    super.key,
  });

  final int index;
  final int count;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return IntrinsicHeight(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: index == count - 1 ? 0 : 64),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: _railWidth,
              child: CustomPaint(
                painter: _RailPainter(
                  index: index,
                  count: count,
                  fill: context.ck.textPrimary,
                  here: context.mirador.link,
                  ground: context.ck.bg,
                ),
              ),
            ),
            const SizedBox(width: 18),
            Expanded(child: child),
          ],
        ),
      ),
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.index,
    required this.count,
    required this.fill,
    required this.here,
    required this.ground,
  });

  final int index;
  final int count;
  final Color fill;
  final Color here;
  final Color ground;

  @override
  void paint(Canvas canvas, Size size) {
    const x = _railWidth / 2;
    final last = index == count - 1;
    if (!last) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x - 2, _nodeY, 4, size.height),
          const Radius.circular(2),
        ),
        Paint()..color = fill,
      );
    }
    if (last) {
      canvas.drawCircle(const Offset(x, _nodeY), 9, Paint()..color = here);
    } else if (index == 0) {
      canvas.drawCircle(const Offset(x, _nodeY), 6, Paint()..color = fill);
    } else {
      canvas.drawCircle(const Offset(x, _nodeY), 6, Paint()..color = ground);
      canvas.drawCircle(
        const Offset(x, _nodeY),
        5,
        Paint()
          ..color = fill
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.index != index ||
      old.count != count ||
      old.fill != fill ||
      old.here != here ||
      old.ground != ground;
}

class _Despues extends StatelessWidget {
  const _Despues({required this.buses, required this.horario});

  final List<PrimerBus> buses;

  /// Marks the times as a timetable, for when the big minutes are live.
  final bool horario;

  @override
  Widget build(BuildContext context) {
    final ck = context.ck;
    final line = BorderSide(color: context.mirador.hairline);
    return Container(
      decoration: BoxDecoration(border: Border(top: line)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 14, bottom: 4),
            child: Row(
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Después',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: ck.textSecondary,
                    ),
                  ),
                ),
                if (horario) ...[
                  const SizedBox(width: 8),
                  const HorarioTag(key: ValueKey('despues-horario')),
                ],
              ],
            ),
          ),
          for (final b in buses)
            Container(
              constraints: const BoxConstraints(minHeight: 52),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(border: Border(bottom: line)),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${b.ruta} hacia ${b.hacia}',
                      style: TextStyle(fontSize: 16, color: ck.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    horaCorta(b.hora),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      fontFeatures: const [FontFeature.tabularFigures()],
                      color: ck.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
