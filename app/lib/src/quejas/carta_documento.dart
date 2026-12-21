import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

const cartaNombre = 'derecho-de-peticion';
const docxMime =
    'application/vnd.openxmlformats-officedocument.wordprocessingml.document';

final _blank = RegExp(r'\[Tu [^\]]+\]');

/// Whether the letter has no bracketed blank left to fill.
bool cartaCompleta(String carta) => !_blank.hasMatch(carta);

Future<Uint8List> cartaPdf(String carta) {
  final doc = pw.Document(title: 'Derecho de petición', author: 'Mirador');
  final style = pw.TextStyle(font: pw.Font.helvetica(), fontSize: 12);
  doc.addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.letter,
      margin: const pw.EdgeInsets.all(72),
      build: (_) => [
        for (final linea in carta.split('\n'))
          linea.isEmpty
              ? pw.SizedBox(height: 12)
              : pw.Paragraph(
                  text: linea,
                  style: style,
                  margin: const pw.EdgeInsets.only(bottom: 2),
                ),
      ],
    ),
  );
  return doc.save();
}

String _xml(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

String _run(String text, {bool blank = false}) =>
    '<w:r>${blank ? '<w:rPr><w:highlight w:val="yellow"/></w:rPr>' : ''}'
    '<w:t xml:space="preserve">${_xml(text)}</w:t></w:r>';

String _paragraph(String linea) {
  final runs = StringBuffer();
  var from = 0;
  for (final match in _blank.allMatches(linea)) {
    if (match.start > from) {
      runs.write(_run(linea.substring(from, match.start)));
    }
    runs.write(_run(match.group(0)!, blank: true));
    from = match.end;
  }
  if (from < linea.length) runs.write(_run(linea.substring(from)));
  return '<w:p>$runs</w:p>';
}

Uint8List cartaDocx(String carta) {
  const contentTypes =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
      '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
      '<Default Extension="xml" ContentType="application/xml"/>'
      '<Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/>'
      '</Types>';
  const rels =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/>'
      '</Relationships>';
  final document =
      '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>'
      '<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main">'
      '<w:body>${carta.split('\n').map(_paragraph).join()}</w:body>'
      '</w:document>';
  final archive = Archive()
    ..addFile(
      ArchiveFile.bytes('[Content_Types].xml', utf8.encode(contentTypes)),
    )
    ..addFile(ArchiveFile.bytes('_rels/.rels', utf8.encode(rels)))
    ..addFile(ArchiveFile.bytes('word/document.xml', utf8.encode(document)));
  return Uint8List.fromList(ZipEncoder().encode(archive));
}
