import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final haptics = <String?>[];

  setUp(() {
    haptics.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add(call.arguments as String?);
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<void> pump(
    WidgetTester tester,
    Widget child, {
    bool reduceMotion = false,
  }) => tester.pumpWidget(
    MaterialApp(
      theme: CkTheme.light,
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
        child: app!,
      ),
      home: Scaffold(body: Center(child: child)),
    ),
  );

  double scaleOf(WidgetTester tester, Finder target) {
    final scale = tester.widget<AnimatedScale>(
      find.ancestor(of: target, matching: find.byType(AnimatedScale)).first,
    );
    return scale.scale;
  }

  Future<TestGesture> pressAndHold(WidgetTester tester, Finder target) async {
    final gesture = await tester.startGesture(tester.getCenter(target));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    return gesture;
  }

  final pressables = <String, Widget Function(VoidCallback)>{
    'CkButton': (onTap) => CkButton(label: 'Pulsar', onPressed: onTap),
    'CkCard': (onTap) => CkCard(onTap: onTap, child: const Text('Pulsar')),
    'CkChip': (onTap) => CkChip(label: 'Pulsar', onTap: onTap),
  };

  for (final entry in pressables.entries) {
    testWidgets('${entry.key} scales to 0.97 while pressed', (tester) async {
      await pump(tester, entry.value(() {}));
      final target = find.text('Pulsar');
      expect(scaleOf(tester, target), 1);

      final gesture = await pressAndHold(tester, target);
      expect(scaleOf(tester, target), 0.97);

      await gesture.up();
      await tester.pumpAndSettle();
      expect(scaleOf(tester, target), 1);
    });

    testWidgets('${entry.key} does not scale under reduced motion', (
      tester,
    ) async {
      await pump(tester, entry.value(() {}), reduceMotion: true);
      final target = find.text('Pulsar');

      final gesture = await pressAndHold(tester, target);
      expect(scaleOf(tester, target), 1);
      await gesture.up();
    });
  }

  testWidgets('a pressed CkPressable darkens its content slightly', (
    tester,
  ) async {
    await pump(tester, CkPressable(onTap: () {}, child: const Text('Pulsar')));
    final target = find.text('Pulsar');
    double wash() {
      final box = tester.widget<DecoratedBox>(
        find
            .ancestor(
              of: target,
              matching: find.byWidgetPredicate(
                (w) =>
                    w is DecoratedBox &&
                    w.position == DecorationPosition.foreground,
              ),
            )
            .first,
      );
      return (box.decoration as BoxDecoration).color!.a;
    }

    expect(wash(), 0);

    final gesture = await pressAndHold(tester, target);
    expect(wash(), closeTo(CkPressable.pressedWash, 0.001));

    await gesture.up();
    await tester.pumpAndSettle();
    expect(wash(), 0);
  });

  testWidgets('a chip stretched by Expanded fills its slot and takes taps', (
    tester,
  ) async {
    var taps = 0;
    await pump(
      tester,
      SizedBox(
        width: 300,
        child: Row(
          children: [
            Expanded(
              child: CkChip(label: 'Pulsar', onTap: () => taps++),
            ),
          ],
        ),
      ),
    );
    final pressable = find.byType(CkPressable);
    expect(tester.getSize(pressable).width, 300);
    expect(tester.getSize(find.byType(InkWell)).width, 300);
    await tester.tapAt(tester.getTopRight(pressable) + const Offset(-8, 8));
    expect(taps, 1);
  });

  testWidgets('the ink covers the border, so the whole chip is the target', (
    tester,
  ) async {
    await pump(
      tester,
      ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: CkChip(label: 'Pulsar', selected: true, onTap: () {}),
      ),
    );
    expect(
      tester.getSize(find.byType(InkWell)),
      tester.getSize(find.byType(CkPressable)),
    );
    expect(tester.getSize(find.byType(InkWell)).height, 48);
  });

  testWidgets('a bordered button keeps its design height', (tester) async {
    await pump(
      tester,
      CkButton(
        label: 'Pulsar',
        variant: CkButtonVariant.secondary,
        onPressed: () {},
      ),
    );
    expect(tester.getSize(find.byType(CkPressable)).height, 52);
  });

  testWidgets('CkCard without onTap is not pressable', (tester) async {
    await pump(tester, const CkCard(child: Text('Pulsar')));
    expect(
      find.ancestor(
        of: find.text('Pulsar'),
        matching: find.byType(CkPressable),
      ),
      findsNothing,
    );
  });

  group('haptics', () {
    testWidgets('a chip tap fires one selection tick', (tester) async {
      await pump(tester, CkChip(label: 'Hoy', onTap: () {}));
      await tester.tap(find.text('Hoy'));
      await tester.pumpAndSettle();
      expect(haptics, ['HapticFeedbackType.selectionClick']);
    });

    testWidgets('a chip whose handler also ticks still fires one tick', (
      tester,
    ) async {
      await pump(tester, CkChip(label: 'Hoy', onTap: CkHaptics.selection));
      await tester.tap(find.text('Hoy'));
      await tester.pumpAndSettle();
      expect(haptics, ['HapticFeedbackType.selectionClick']);
    });

    testWidgets('a chip without onTap stays silent', (tester) async {
      await pump(tester, const CkChip(label: 'Hoy'));
      await tester.tap(find.text('Hoy'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
    });

    testWidgets('a switch toggle fires one selection tick', (tester) async {
      var value = false;
      await pump(
        tester,
        StatefulBuilder(
          builder: (context, setState) => CkSwitch(
            value: value,
            onChanged: (v) => setState(() => value = v),
          ),
        ),
      );
      await tester.tap(find.byType(CkSwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);
      expect(haptics, ['HapticFeedbackType.selectionClick']);
    });

    testWidgets('a disabled switch stays silent', (tester) async {
      await pump(tester, const CkSwitch(value: false, onChanged: null));
      await tester.tap(find.byType(CkSwitch), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
    });

    testWidgets('a card tap fires no haptic', (tester) async {
      await pump(tester, CkCard(onTap: () {}, child: const Text('Tarjeta')));
      await tester.tap(find.text('Tarjeta'));
      await tester.pumpAndSettle();
      expect(haptics, isEmpty);
    });
  });

  group('focus ring', () {
    Finder ring() => find.byKey(CkPressable.focusRingKey);

    testWidgets('keyboard focus shows the ring, touch focus does not', (
      tester,
    ) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await pump(
        tester,
        CkPressable(onTap: () {}, focusNode: node, child: const Text('Pulsar')),
      );

      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTouch;
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(ring(), findsNothing);

      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      await tester.pumpAndSettle();
      expect(ring(), findsOneWidget);

      node.unfocus();
      await tester.pumpAndSettle();
      expect(ring(), findsNothing);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });

    testWidgets('the ring does not change the layout size', (tester) async {
      final node = FocusNode();
      addTearDown(node.dispose);
      await pump(
        tester,
        CkPressable(
          onTap: () {},
          focusNode: node,
          child: const SizedBox(width: 80, height: 40),
        ),
      );
      final before = tester.getSize(find.byType(CkPressable));
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      node.requestFocus();
      await tester.pumpAndSettle();
      expect(ring(), findsOneWidget);
      expect(tester.getSize(find.byType(CkPressable)), before);
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.automatic;
    });
  });
}
