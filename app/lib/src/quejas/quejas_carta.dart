import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../compartir/card_sharer.dart';
import '../compartir/share_card.dart';
import 'carta_documento.dart';
import 'peticion.dart';
import 'quejas_cubit.dart';
import 'quejas_screen.dart';
import 'quejas_state.dart';
import 'quejas_widgets.dart';

class CartaCompleta extends StatefulWidget {
  const CartaCompleta({required this.state, required this.cubit, super.key});

  final QuejasState state;
  final QuejasCubit cubit;

  @override
  State<CartaCompleta> createState() => _CartaCompletaState();
}

class _CartaCompletaState extends State<CartaCompleta> {
  late final _carta = TextEditingController(text: widget.state.carta);

  @override
  void dispose() {
    _carta.dispose();
    super.dispose();
  }

  Future<void> _fecha() async {
    final state = widget.state;
    final elegida = await showCkDatePicker(
      context: context,
      initialDate: state.fechaRadicacion,
      firstDate: state.hoy.subtract(const Duration(days: 120)),
      lastDate: state.hoy,
      helpText: 'Fecha en que radicas la carta',
    );
    if (elegida != null) widget.cubit.cambiarRadicacion(elegida);
  }

  Future<void> _compartir(
    Future<Uint8List> Function() archivo,
    String ext,
    String mime,
  ) async {
    final sharer = context.read<CardSharer>();
    final messenger = ScaffoldMessenger.of(context);
    try {
      await sharer.shareFile(
        await archivo(),
        name: '$cartaNombre.$ext',
        mimeType: mime,
      );
    } catch (_) {
      messenger.showSnackBar(
        const SnackBar(content: Text('No pudimos crear el documento.')),
      );
    }
  }

  Future<void> _pdf() =>
      _compartir(() => cartaPdf(_carta.text), 'pdf', 'application/pdf');

  Future<void> _docx() =>
      _compartir(() async => cartaDocx(_carta.text), 'docx', docxMime);

  Future<void> _copiar() async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: _carta.text));
    messenger.showSnackBar(const SnackBar(content: Text('Copiamos la carta.')));
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final tema = state.tema!;
    final secundario = quejaTexto(context, size: 15, secundario: true);
    return QuejaPagina(
      titulo: 'Tu carta está lista',
      subtitulo: 'Puedes cambiarla. Completa lo que está entre corchetes.',
      volver: 'Tu carta',
      onVolver: widget.cubit.cambiarRespuestas,
      children: [
        const QuejaNota(
          icon: CkIcons.info,
          tone: CkSemantic.warning,
          texto: '$peticionAviso $ayudaGratis',
        ),
        const SizedBox(height: 16),
        QuejaTarjeta(
          padding: const EdgeInsets.all(12),
          child: TextField(
            controller: _carta,
            onChanged: widget.cubit.editarCarta,
            keyboardType: TextInputType.multiline,
            minLines: 12,
            maxLines: null,
            style: quejaTexto(context, size: 15),
            decoration: const InputDecoration(
              labelText: 'Tu carta',
              alignLabelWithHint: true,
              border: InputBorder.none,
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          'La carta se arma en tu celular. Solo sale cuando tú la envías. '
          'Guardamos el borrador en tu celular, sin tu nombre, tu cédula ni '
          'tu dirección.',
          style: secundario,
        ),
        const SizedBox(height: 16),
        QuejaTarjeta(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const QuejaTitulo('Plazo para responder'),
              Semantics(
                liveRegion: true,
                child: Text(state.plazoTexto, style: quejaTexto(context)),
              ),
              const SizedBox(height: 4),
              Text(
                state.restanteTexto,
                style: quejaTexto(context, weight: FontWeight.w700),
              ),
              const SizedBox(height: 4),
              Text(
                'Son $diasParaResponder días hábiles (Ley 1755 de 2015). No '
                'cuentan sábados, domingos ni festivos.',
                style: secundario,
              ),
              const SizedBox(height: 8),
              CkButton(
                label: 'Cambiar la fecha',
                icon: CkIcons.editCalendar,
                variant: CkButtonVariant.ghost,
                fullWidth: true,
                onPressed: _fecha,
              ),
              CkButton(
                label: 'Compartir el plazo',
                icon: CkIcons.share,
                variant: CkButtonVariant.ghost,
                fullWidth: true,
                onPressed: () => showShareCard(
                  context,
                  ShareCardData(
                    titulo: 'Plazo de mi petición',
                    lineas: [state.plazoTexto, state.restanteTexto],
                    fuente:
                        'Son $diasParaResponder días hábiles (Ley 1755 de '
                        '2015), sin sábados, domingos ni festivos.',
                  ),
                ),
              ),
            ],
          ),
        ),
        const QuejaTitulo('Envíala'),
        const SizedBox(height: 4),
        CkButton(
          label: 'Enviar por WhatsApp',
          icon: CkIcons.share,
          fullWidth: true,
          onPressed: () => abrirEnlace(
            context,
            enlaceWhatsApp(_carta.text),
            failure: sinWhatsApp,
          ),
        ),
        const SizedBox(height: 12),
        CkButton(
          label: 'Enviar por correo',
          variant: CkButtonVariant.secondary,
          icon: CkIcons.mail,
          fullWidth: true,
          onPressed: () => abrirEnlace(context, enlaceCorreo(_carta.text)),
        ),
        const SizedBox(height: 12),
        CkButton(
          label: 'Copiar la carta',
          variant: CkButtonVariant.secondary,
          icon: CkIcons.copy,
          fullWidth: true,
          onPressed: _copiar,
        ),
        const SizedBox(height: 12),
        ValueListenableBuilder(
          valueListenable: _carta,
          builder: (context, value, _) {
            final completa = cartaCompleta(value.text);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                CkButton(
                  label: 'Descargar PDF',
                  variant: CkButtonVariant.secondary,
                  icon: CkIcons.pdf,
                  fullWidth: true,
                  onPressed: completa ? _pdf : null,
                ),
                if (!completa) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Para el PDF completa lo que está entre corchetes. O '
                    'descarga el Word y llénalo allá.',
                    style: secundario,
                  ),
                ],
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        CkButton(
          label: 'Descargar Word (.docx)',
          variant: CkButtonVariant.secondary,
          icon: CkIcons.descriptionField,
          fullWidth: true,
          onPressed: _docx,
        ),
        const SizedBox(height: 20),
        Text(
          'Si no te responden a tiempo, puedes quejarte ante la '
          '${tema.entidad}.',
          style: quejaTexto(context),
        ),
        const SizedBox(height: 8),
        CkButton(
          label: 'Ir a la página oficial',
          variant: CkButtonVariant.secondary,
          icon: CkIcons.openInNew,
          fullWidth: true,
          onPressed: () => abrirEnlace(context, tema.canal),
        ),
        const SizedBox(height: 16),
        CkButton(
          label: 'Seguir: radicar la carta',
          icon: CkIcons.check,
          fullWidth: true,
          onPressed: widget.cubit.seguirARadicar,
        ),
        const SizedBox(height: 8),
        CkButton(
          label: 'Borrar mi carta',
          variant: CkButtonVariant.ghost,
          icon: CkIcons.delete,
          fullWidth: true,
          onPressed: widget.cubit.borrar,
        ),
      ],
    );
  }
}
