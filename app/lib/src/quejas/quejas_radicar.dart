import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../ui/mirador_card.dart';
import 'dias_habiles.dart';
import 'mis_quejas_cubit.dart';
import 'peticion.dart';
import 'quejas_cubit.dart';
import 'quejas_screen.dart';
import 'quejas_state.dart';
import 'quejas_widgets.dart';

class Radicar extends StatefulWidget {
  const Radicar({required this.state, required this.cubit, super.key});

  final QuejasState state;
  final QuejasCubit cubit;

  @override
  State<Radicar> createState() => _RadicarState();
}

class _RadicarState extends State<Radicar> {
  late final _radicado = TextEditingController(text: widget.state.radicado);
  var _guardando = false;

  @override
  void dispose() {
    _radicado.dispose();
    super.dispose();
  }

  Future<void> _fecha() async {
    final state = widget.state;
    final elegida = await showCkDatePicker(
      context: context,
      initialDate: state.fechaRadicacion,
      firstDate: state.hoy.subtract(const Duration(days: 120)),
      lastDate: state.hoy,
      helpText: 'Fecha en que radicaste la carta',
    );
    if (elegida != null) widget.cubit.cambiarRadicacion(elegida);
  }

  Future<void> _copiar() async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: widget.state.carta));
    messenger.showSnackBar(const SnackBar(content: Text('Copiamos la carta.')));
  }

  Future<void> _guardar() async {
    if (_guardando) return;
    setState(() => _guardando = true);
    final state = widget.state;
    final cubit = widget.cubit;
    FocusScope.of(context).unfocus();
    await context.read<MisQuejasCubit>().guardar(
      tema: state.tema!,
      radicacion: state.fechaRadicacion,
      entidad: state.entidad,
      radicado: state.radicado,
    );
    cubit.borrar();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final cubit = widget.cubit;
    final entidad = state.entidad.trim().isEmpty
        ? state.tema!.primero
        : state.entidad.trim();
    return QuejaPagina(
      titulo: 'Radícala',
      subtitulo: radicarIntro,
      volver: 'Tu carta',
      onVolver: cubit.atras,
      children: [
        const QuejaPasos(actual: 3),
        const QuejaTitulo('¿Cómo la envías?'),
        MiradorCard(
          radius: 24,
          child: Column(
            children: [
              QuejaFila(
                icon: CkIcons.mail,
                titulo: 'Por correo',
                subtitulo: 'Abre tu correo con la carta ya escrita',
                onTap: () => abrirEnlace(context, enlaceCorreo(state.carta)),
              ),
              QuejaFila(
                icon: CkIcons.globe,
                titulo: 'Por su página web',
                subtitulo:
                    'Copia la carta y pégala en el formulario de PQRS de $entidad',
                divisor: true,
                onTap: _copiar,
              ),
              QuejaFila(
                icon: CkIcons.business,
                titulo: 'En persona',
                subtitulo: 'Imprímela y pide que te sellen una copia',
                divisor: true,
                onTap: cubit.verCarta,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        QuejaTarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CkInput(
                label: 'Número de radicado',
                placeholder: 'Ej.: 2026-123456',
                icon: CkIcons.descriptionField,
                controller: _radicado,
                onChanged: (v) => cubit.escribir(radicado: v),
                textInputAction: TextInputAction.done,
              ),
              const SizedBox(height: 16),
              Text(
                'Fecha en que la radicaste',
                style: quejaTexto(
                  context,
                  size: 15,
                  weight: FontWeight.w600,
                  secundario: true,
                ),
              ),
              const SizedBox(height: 6),
              Semantics(
                button: true,
                label:
                    'Fecha en que la radicaste: ${fechaEnPalabras(state.fechaRadicacion, conDia: false)}',
                onTap: _fecha,
                excludeSemantics: true,
                child: MiradorCard(
                  radius: 14,
                  onTap: _fecha,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 52),
                    child: Row(
                      children: [
                        Icon(
                          CkIcons.editCalendar,
                          size: 22,
                          color: context.ck.textSecondary,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            fechaEnPalabras(
                              state.fechaRadicacion,
                              conDia: false,
                            ),
                            style: quejaTexto(context),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: context.ckSemantic(CkSemantic.info).bg,
            borderRadius: BorderRadius.circular(CkRadius.lg),
          ),
          child: Semantics(
            liveRegion: true,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const QuejaIcono(icon: CkIcons.notificationsActive, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.recordatorioTitulo,
                        style: quejaTexto(context, weight: FontWeight.w600),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        state.recordatorioDetalle,
                        style: quejaTexto(context, size: 15, secundario: true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        CkButton(
          label: 'Guardar y activar recordatorio',
          icon: CkIcons.notificationsActive,
          fullWidth: true,
          onPressed: _guardando ? null : _guardar,
        ),
        const SizedBox(height: 8),
        Text(
          misQuejasPrivacidad,
          style: quejaTexto(context, size: 13, secundario: true),
        ),
      ],
    );
  }
}
