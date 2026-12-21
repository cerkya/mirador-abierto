import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/medicinas/medicina_catalog.dart';
import 'package:mirador/src/medicinas/medicina_models.dart';
import 'package:mirador/src/medicinas/medicinas_cubit.dart';
import 'package:mirador/src/medicinas/medicinas_state.dart';
import 'package:mirador/src/medicinas/registro_ocr.dart';

import 'fixtures.dart';

void main() {
  late MedicinaIndex index;

  setUp(() => index = sampleIndex());

  MedicinasCubit cubitWith(FakeMedicinaCatalog catalog) =>
      MedicinasCubit(catalog);

  group('loading the catalog', () {
    blocTest<MedicinasCubit, MedicinasState>(
      'a stored catalog opens the form at once and refreshes behind it',
      build: () => cubitWith(
        FakeMedicinaCatalog(
          storedIndex: index,
          refreshResult: const CatalogSkipped(),
        ),
      ),
      act: (c) => c.ensureLoaded(),
      expect: () => [
        const MedicinasState(status: MedicinasStatus.loading),
        MedicinasState(
          status: MedicinasStatus.form,
          generado: DateTime(2026, 11, 29),
        ),
      ],
    );

    test('first run waits for the download and then opens the form', () async {
      final catalog = FakeMedicinaCatalog(refreshResult: CatalogUpdated(index));
      final cubit = cubitWith(catalog);
      await cubit.ensureLoaded();
      expect(cubit.state.status, MedicinasStatus.form);
      expect(catalog.refreshCalls, 1);
    });

    test('first run offline says so', () async {
      final cubit = cubitWith(
        FakeMedicinaCatalog(refreshResult: const CatalogUnreachable()),
      );
      await cubit.ensureLoaded();
      expect(cubit.state.status, MedicinasStatus.offline);
      expect(cubit.state.spoken, medicinasOfflineMessage);
    });

    test('first run with a server error says so', () async {
      final cubit = cubitWith(
        FakeMedicinaCatalog(refreshResult: const CatalogFailed()),
      );
      await cubit.ensureLoaded();
      expect(cubit.state.status, MedicinasStatus.failure);
      expect(cubit.state.spoken, medicinasFailureMessage);
    });

    test('retry downloads again and recovers', () async {
      final catalog = FakeMedicinaCatalog(
        refreshResult: const CatalogUnreachable(),
      );
      final cubit = cubitWith(catalog);
      await cubit.ensureLoaded();
      catalog.refreshResult = CatalogUpdated(index);
      await cubit.retry();
      expect(cubit.state.status, MedicinasStatus.form);
    });

    test('offline with a stored catalog keeps the form', () async {
      final cubit = cubitWith(
        FakeMedicinaCatalog(
          storedIndex: index,
          refreshResult: const CatalogUnreachable(),
        ),
      );
      await cubit.ensureLoaded();
      expect(cubit.state.status, MedicinasStatus.form);
    });

    test(
      'a fresh catalog arriving behind the form is used for the next search',
      () async {
        final catalog = FakeMedicinaCatalog(
          storedIndex: sampleIndex(items: [raroJson]),
          refreshResult: CatalogUpdated(index),
        );
        final cubit = cubitWith(catalog);
        await cubit.ensureLoaded();
        await cubit.search('losartan');
        expect(cubit.state.status, MedicinasStatus.verdict);
      },
    );

    test('opening the section twice loads once', () async {
      final catalog = FakeMedicinaCatalog(storedIndex: index);
      final cubit = cubitWith(catalog);
      await cubit.ensureLoaded();
      await cubit.ensureLoaded();
      expect(catalog.storedCalls, 1);
      expect(catalog.refreshCalls, 1);
    });

    test('closing while the download runs emits nothing afterwards', () async {
      final catalog = FakeMedicinaCatalog(refreshResult: CatalogUpdated(index))
        ..gate = Completer<void>();
      final cubit = cubitWith(catalog);
      final loading = cubit.ensureLoaded();
      await Future<void>.delayed(Duration.zero);
      await cubit.close();
      catalog.gate!.complete();
      await loading;
      expect(cubit.isClosed, isTrue);
    });
  });

  group('searching', () {
    Future<MedicinasCubit> ready() async {
      final cubit = cubitWith(FakeMedicinaCatalog(storedIndex: index));
      await cubit.ensureLoaded();
      return cubit;
    }

    test('one match goes straight to its verdict', () async {
      final cubit = await ready();
      await cubit.search(' losartan ');
      expect(cubit.state.status, MedicinasStatus.verdict);
      expect(cubit.state.selected!.registro, 'INVIMA 2019M-0012345-R1');
      expect(cubit.state.query, 'losartan');
    });

    test('several matches ask which one', () async {
      final cubit = cubitWith(
        FakeMedicinaCatalog(
          storedIndex: sampleIndex(
            items: [
              losartanJson,
              {
                ...losartanJson,
                'registro': 'INVIMA 2019M-9',
                'producto': 'LOSARTAN GENFAR',
              },
            ],
          ),
        ),
      );
      await cubit.ensureLoaded();
      await cubit.search('losartan');
      expect(cubit.state.status, MedicinasStatus.results);
      expect(cubit.state.results, hasLength(2));
      expect(cubit.state.total, 2);
      await cubit.pick(cubit.state.results.first);
      expect(cubit.state.status, MedicinasStatus.verdict);
    });

    test('no match reads as not found and keeps the query', () async {
      final cubit = await ready();
      await cubit.search('zzzz');
      expect(cubit.state.status, MedicinasStatus.noResult);
      expect(cubit.state.spoken, contains('No encontramos este registro'));
      expect(cubit.state.noResultMessage, contains('“zzzz”'));
    });

    test('a blank search does nothing', () async {
      final cubit = await ready();
      await cubit.search('   ');
      expect(cubit.state.status, MedicinasStatus.form);
    });

    test('reset goes back to the form', () async {
      final cubit = await ready();
      await cubit.search('losartan');
      cubit.reset();
      expect(cubit.state.status, MedicinasStatus.form);
      expect(cubit.state.query, '');
    });

    test('a search before the catalog is ready does nothing', () async {
      final cubit = cubitWith(FakeMedicinaCatalog());
      await cubit.search('losartan');
      expect(cubit.state.status, MedicinasStatus.idle);
    });
  });

  group('what Escuchar reads', () {
    test('the form, a verdict and the loading message', () async {
      final cubit = cubitWith(FakeMedicinaCatalog(storedIndex: index));
      expect(cubit.state.spoken, medicinasTitle);
      await cubit.ensureLoaded();
      expect(cubit.state.spoken, medicinasTitle);
      await cubit.search('losartan');
      expect(
        cubit.state.spoken,
        'Registro INVIMA vigente. Vence en 12 de marzo de 2097.',
      );
      expect(
        const MedicinasState(status: MedicinasStatus.loading).spoken,
        medicinasLoadingMessage,
      );
    });
  });

  group('scanning the box', () {
    Future<MedicinasCubit> ready(LecturaCaja lectura) async {
      final cubit = MedicinasCubit(
        FakeMedicinaCatalog(storedIndex: index),
        lector: FakeLectorDeCaja(lectura),
      );
      await cubit.ensureLoaded();
      return cubit;
    }

    test('a registro on the box opens its verdict', () async {
      final cubit = await ready(
        const LecturaLeida('LOSARTÁN\nINVIMA 2019M-0012345-R1\nLote 4'),
      );
      await cubit.escanear();
      expect(cubit.state.status, MedicinasStatus.verdict);
      expect(
        cubit.state.selected?.producto,
        'LOSARTÁN POTÁSICO 50 MG TABLETAS',
      );
      expect(cubit.state.query, '2019M-0012345-R1');
    });

    test('the first registro the catalog knows wins', () async {
      final cubit = await ready(
        const LecturaLeida('2001M-0000001 y 2008M-0007777'),
      );
      await cubit.escanear();
      expect(cubit.state.status, MedicinasStatus.verdict);
      expect(cubit.state.selected?.producto, 'CAFIASPIRINA');
    });

    test('a registro the catalog does not have says so', () async {
      final cubit = await ready(const LecturaLeida('INVIMA 2001M-0000001'));
      await cubit.escanear();
      expect(cubit.state.status, MedicinasStatus.noResult);
      expect(cubit.state.query, '2001M-0000001');
    });

    test('a photo with no registro asks to try closer or to type it', () async {
      final cubit = await ready(const LecturaLeida('Tabletas 50 mg'));
      await cubit.escanear();
      expect(cubit.state.status, MedicinasStatus.form);
      expect(cubit.state.aviso, medicinasScanNothingMessage);
      expect(cubit.state.spoken, medicinasScanNothingMessage);
    });

    test('a camera failure says so and keeps the form', () async {
      final cubit = await ready(const LecturaFallida());
      await cubit.escanear();
      expect(cubit.state.status, MedicinasStatus.form);
      expect(cubit.state.aviso, medicinasScanFailedMessage);
    });

    blocTest<MedicinasCubit, MedicinasState>(
      'closing the camera goes back to the form without a message',
      build: () => MedicinasCubit(
        FakeMedicinaCatalog(storedIndex: index),
        lector: FakeLectorDeCaja(),
      ),
      act: (c) async {
        await c.ensureLoaded();
        await c.escanear();
      },
      skip: 2,
      expect: () => [
        MedicinasState(
          status: MedicinasStatus.reading,
          generado: DateTime(2026, 11, 29),
        ),
        MedicinasState(
          status: MedicinasStatus.form,
          generado: DateTime(2026, 11, 29),
        ),
      ],
    );

    test('searching by hand clears the scan message', () async {
      final cubit = await ready(const LecturaFallida());
      await cubit.escanear();
      cubit.reset();
      expect(cubit.state.aviso, isNull);
    });
  });
}
