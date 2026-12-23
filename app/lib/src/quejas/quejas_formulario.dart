import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import '../ui/mirador_card.dart';
import '../ui/mirador_tokens.dart';
import 'quejas_cubit.dart';
import 'quejas_state.dart';
import 'quejas_widgets.dart';

class Formulario extends StatefulWidget {
  const Formulario({required this.state, required this.cubit, super.key});

  final QuejasState state;
  final QuejasCubit cubit;

  @override
  State<Formulario> createState() => _FormularioState();
}

class _FormularioState extends State<Formulario> {
  late final _entidad = TextEditingController(text: widget.state.entidad);
  late final _nombre = TextEditingController(text: widget.state.nombre);
  late final _documento = TextEditingController(text: widget.state.documento);
  late final _hechos = TextEditingController(text: widget.state.hechos);
  late final _peticion = TextEditingController(text: widget.state.peticion);
  late final _direccion = TextEditingController(text: widget.state.direccion);
  var _datosAbiertos = false;

  @override
  void dispose() {
    _entidad.dispose();
    _nombre.dispose();
    _documento.dispose();
    _hechos.dispose();
    _peticion.dispose();
    _direccion.dispose();
    super.dispose();
  }

  void _escribir([String? _]) => widget.cubit.escribir(
    entidad: _entidad.text,
    nombre: _nombre.text,
    documento: _documento.text,
    hechos: _hechos.text,
    peticion: _peticion.text,
    direccion: _direccion.text,
  );

  void _elegir(String entidad) {
    _entidad.text = entidad;
    _escribir();
  }

  void _alternarDatos() => setState(() => _datosAbiertos = !_datosAbiertos);

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final tema = state.tema!;
    final falta = state.faltaTexto;
    final resumen = state.datosResumen;
    return QuejaPagina(
      titulo: 'Tu carta',
      subtitulo: 'Responde cada pregunta con una frase corta.',
      volver: tema.titulo,
      onVolver: widget.cubit.atras,
      children: [
        const QuejaPasos(actual: 2),
        const SizedBox(height: 10),
        QuejaTarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CkInput(
                label: tema.preguntaEntidad,
                placeholder:
                    'Ej.: ${tema.sugerencias.firstOrNull ?? tema.destinatario}',
                icon: CkIcons.bank,
                controller: _entidad,
                onChanged: _escribir,
                textInputAction: TextInputAction.next,
              ),
              if (tema.sugerencias.isNotEmpty) ...[
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final s in tema.sugerencias)
                      CkChip(
                        label: s,
                        selected: state.entidad.trim() == s,
                        onTap: () => _elegir(s),
                      ),
                  ],
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),
        QuejaTarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              CkInput(
                label: '¿Qué pasó?',
                placeholder: 'Ej.: ${tema.ejemploHechos}',
                multiline: true,
                controller: _hechos,
                onChanged: _escribir,
              ),
              const SizedBox(height: 16),
              CkInput(
                label: '¿Qué pides?',
                placeholder: 'Ej.: ${tema.ejemploPeticion}',
                multiline: true,
                controller: _peticion,
                onChanged: _escribir,
              ),
            ],
          ),
        ),
        const SizedBox(height: 10),
        MiradorCard(
          radius: 25,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                button: true,
                expanded: _datosAbiertos,
                label: [
                  'Tus datos',
                  if (resumen.isNotEmpty) resumen,
                  ?falta,
                ].join('. '),
                onTap: _alternarDatos,
                excludeSemantics: true,
                child: InkWell(
                  onTap: _alternarDatos,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 10,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(minHeight: 48),
                      child: Row(
                        children: [
                          Icon(
                            CkIcons.group,
                            size: 22,
                            color: context.ck.textSecondary,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Tus datos',
                                  style: quejaTexto(
                                    context,
                                    weight: FontWeight.w600,
                                  ),
                                ),
                                if (resumen.isNotEmpty)
                                  Text(
                                    resumen,
                                    style: quejaTexto(
                                      context,
                                      size: 15,
                                      secundario: true,
                                    ),
                                  ),
                                if (falta != null)
                                  Text(
                                    falta,
                                    style: quejaTexto(
                                      context,
                                      size: 15,
                                      weight: FontWeight.w600,
                                      color: context.mirador.statusRed,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          Icon(
                            _datosAbiertos
                                ? CkIcons.chevronUp
                                : CkIcons.chevronRight,
                            size: 20,
                            color: context.ck.textSecondary,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (_datosAbiertos)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      CkInput(
                        label: 'Tu nombre completo',
                        placeholder: 'Ej.: María Pérez',
                        controller: _nombre,
                        onChanged: _escribir,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 16),
                      CkInput(
                        label: 'Tu cédula',
                        controller: _documento,
                        onChanged: _escribir,
                        keyboardType: TextInputType.number,
                        textInputAction: TextInputAction.next,
                      ),
                      const SizedBox(height: 16),
                      CkInput(
                        label: 'Tu correo o dirección',
                        helper:
                            'Ahí te llega la respuesta. Se queda en tu celular.',
                        controller: _direccion,
                        onChanged: _escribir,
                        keyboardType: TextInputType.emailAddress,
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Stack(
          clipBehavior: Clip.none,
          children: [
            MiradorCard(
              radius: 12,
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 14),
              child: Text(
                state.vistaPrevia,
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
                style: quejaTexto(context, size: 15),
              ),
            ),
            Positioned(
              top: -10,
              right: 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: context.mirador.soft,
                  borderRadius: BorderRadius.circular(CkRadius.pill),
                ),
                child: Text(
                  'Así va tu carta',
                  style: quejaTexto(context, size: 13, weight: FontWeight.w600),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        CkButton(
          label: 'Ver la carta completa',
          variant: CkButtonVariant.ghost,
          icon: CkIcons.descriptionField,
          fullWidth: true,
          onPressed: state.puedeArmar ? widget.cubit.armar : null,
        ),
        const SizedBox(height: 8),
        CkButton(
          label: 'Seguir: radicar la carta',
          icon: CkIcons.check,
          fullWidth: true,
          onPressed: state.puedeArmar ? widget.cubit.radicar : null,
        ),
      ],
    );
  }
}
