import 'package:flutter_test/flutter_test.dart';
import 'package:mirador/src/paraderos/device_location.dart';
import 'package:mirador/src/paraderos/geo.dart';
import 'package:mirador/src/settings/municipio_copy.dart';
import 'package:mirador/src/settings/settings.dart';

import '../paraderos/fakes.dart' show FakeDeviceLocation;
import 'hoy_harness.dart';

const medellin = GeoPoint(6.2499, -75.5683);

const _sinBus = {Movilidad.pie};

void main() {
  late HoyHarness h;

  setUp(() {
    h = HoyHarness(
      location: FakeDeviceLocation(
        checked: LocationAccess.granted,
        position: medellin,
      ),
    );
  });

  Finder tarjeta() => find.text(municipioSugerenciaTitulo('Medellín'));

  testWidgets('check says serviceOff: no card, no read, no request', (
    tester,
  ) async {
    h.location!.checked = LocationAccess.serviceOff;
    await h.pump(tester, movilidad: _sinBus);
    expect(tarjeta(), findsNothing);
    expect(h.location!.reads, 0);
    expect(h.location!.requests, 0);
  });

  testWidgets('check says deniedForever: no card, no read, no request', (
    tester,
  ) async {
    h.location!.checked = LocationAccess.deniedForever;
    await h.pump(tester, movilidad: _sinBus);
    expect(tarjeta(), findsNothing);
    expect(h.location!.reads, 0);
    expect(h.location!.requests, 0);
  });

  testWidgets('extra rebuilds in one start still read once', (tester) async {
    await h.pump(tester, movilidad: _sinBus);
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(h.location!.reads, 1);
    expect(h.location!.checks, 1);
  });
}
