import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/compartir/mirador_link.dart';
import 'package:mirador/src/compartir/share_card.dart';

void main() {
  group('MiradorLink.uri', () {
    test('builds the public page of each result from public ids only', () {
      expect(
        const ObraLink('CO1.PCCNTR.1047102').uri.toString(),
        'https://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1047102',
      );
      expect(
        const EmpresaLink('890903938').uri.toString(),
        'https://api-mirador.cerkya.com/ver/empresa/890903938',
      );
      expect(
        PreciosLink(DateTime(2026, 11, 27)).uri.toString(),
        'https://api-mirador.cerkya.com/ver/precios/2026-11-27',
      );
      expect(
        const PlataLink('Ibagué', 2026).uri.toString(),
        'https://api-mirador.cerkya.com/ver/plata/Ibagu%C3%A9/2026',
      );
    });
  });

  group('MiradorLink.parse', () {
    test('reads the app link, the custom scheme and a bare route', () {
      expect(
        MiradorLink.parse(
          'https://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1047102',
        ),
        const ObraLink('CO1.PCCNTR.1047102'),
      );
      expect(
        MiradorLink.parse('mirador://abrir/ver/empresa/890903938'),
        const EmpresaLink('890903938'),
      );
      expect(
        MiradorLink.parse('/ver/precios/2026-11-27'),
        PreciosLink(DateTime(2026, 11, 27)),
      );
      expect(
        MiradorLink.parse(
          'https://api-mirador.cerkya.com/ver/plata/Ibagu%C3%A9/2026',
        ),
        const PlataLink('Ibagué', 2026),
      );
    });

    test('round-trips every link through its page address', () {
      final links = <MiradorLink>[
        const ObraLink('CO1.PCCNTR.9'),
        const EmpresaLink('900123456'),
        PreciosLink(DateTime(2026, 1, 2)),
        const PlataLink('San José del Guaviare', 2025),
      ];
      for (final link in links) {
        expect(MiradorLink.parse(link.uri.toString()), link);
      }
    });

    test('rejects links from other hosts and schemes', () {
      for (final l in [
        'https://otro.example/ver/obra/CO1.PCCNTR.1',
        'http://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1',
        'mirador://otro/ver/obra/CO1.PCCNTR.1',
        'javascript://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1',
      ]) {
        expect(MiradorLink.parse(l), isNull, reason: l);
      }
    });

    test('ignores anything that is not a Mirador result', () {
      for (final route in [
        '/',
        '',
        '/ver/',
        '/ver/obra/123',
        '/ver/obra/CO1.PCCNTR.1/extra',
        '/ver/empresa/1020304050',
        '/ver/empresa/12345',
        '/ver/precios/2026-13-45',
        '/ver/precios/ayer',
        '/ver/plata/Ibagué/26',
        '/ver/plata/Ib/2026',
        '/ver/otra/cosa',
        '/v1/obras',
        'https://otro.example/obra/CO1.PCCNTR.1',
        '%%%',
      ]) {
        expect(MiradorLink.parse(route), isNull, reason: route);
      }
    });
  });

  test('a share card carries its page address as the last line', () {
    final data = ShareCardData(
      titulo: 'Puente',
      lineas: const ['Vale 1'],
      fuente: 'SECOP',
      enlace: const ObraLink('CO1.PCCNTR.1').uri,
    );
    expect(
      data.texto.split('\n').last,
      'https://api-mirador.cerkya.com/ver/obra/CO1.PCCNTR.1',
    );
    const sinEnlace = ShareCardData(titulo: 'Puente', lineas: [], fuente: 'S');
    expect(sinEnlace.texto.split('\n').last, shareCardFirma);
  });
}
