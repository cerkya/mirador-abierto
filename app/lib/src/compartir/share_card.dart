import 'package:core_ui/core_ui.dart';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';

class ShareCardData extends Equatable {
  const ShareCardData({
    required this.titulo,
    required this.lineas,
    required this.fuente,
    this.chip,
    this.tono,
    this.enlace,
  });

  final String titulo;
  final List<String> lineas;
  final String fuente;
  final String? chip;
  final CkSemantic? tono;

  /// The public web page of what is shared, sent as the last line.
  final Uri? enlace;

  String get texto => [
    ?chip,
    titulo,
    ...lineas,
    fuente,
    shareCardFirma,
    ?enlace?.toString(),
  ].join('\n');

  @override
  List<Object?> get props => [titulo, lineas, fuente, chip, tono, enlace];
}

const shareCardFirma = 'Mirador · datos públicos de Colombia, gratis';

class ShareCard extends StatelessWidget {
  const ShareCard({required this.data, super.key});

  static const width = 360.0;

  final ShareCardData data;

  @override
  Widget build(BuildContext context) {
    return MediaQuery(
      data: MediaQuery.of(context).copyWith(textScaler: TextScaler.noScaling),
      child: Theme(
        data: CkTheme.light,
        child: Builder(builder: _card),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final ck = context.ck;
    final tono = data.tono;
    final style = tono == null ? null : context.ckSemantic(tono);
    return Container(
      width: width,
      padding: const EdgeInsets.all(20),
      color: ck.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Mirador',
            style: text.titleMedium?.copyWith(
              color: ck.accentBlue,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: style?.bg ?? ck.surfaceSunken,
              borderRadius: BorderRadius.circular(CkRadius.lg),
              border: Border.all(color: style?.border ?? ck.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (data.chip != null && style != null) ...[
                  Row(
                    children: [
                      Icon(style.icon, color: style.label, size: 22),
                      const SizedBox(width: 6),
                      Text(
                        data.chip!,
                        style: text.titleSmall?.copyWith(
                          color: style.label,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
                Text(
                  data.titulo,
                  style: text.titleLarge?.copyWith(
                    color: ck.textPrimary,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                for (final linea in data.lineas) ...[
                  const SizedBox(height: 8),
                  Text(
                    linea,
                    style: text.bodyLarge?.copyWith(color: ck.textPrimary),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            data.fuente,
            style: text.bodyMedium?.copyWith(color: ck.textSecondary),
          ),
          const SizedBox(height: 4),
          Text(
            shareCardFirma,
            style: text.bodySmall?.copyWith(color: ck.textSecondary),
          ),
        ],
      ),
    );
  }
}
