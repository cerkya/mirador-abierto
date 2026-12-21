import 'package:core_ui/core_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final calls = <MethodCall>[];

  setUp(() {
    calls.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') calls.add(call);
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  Future<String?> record(void Function() verb) async {
    verb();
    await pumpEventQueue();
    return calls.single.arguments as String?;
  }

  group('CkHaptics vocabulary', () {
    test('tap is a selection click', () async {
      expect(await record(CkHaptics.tap), 'HapticFeedbackType.selectionClick');
    });

    test('confirm is a light impact', () async {
      expect(await record(CkHaptics.confirm), 'HapticFeedbackType.lightImpact');
    });

    test('error is a heavy impact', () async {
      expect(await record(CkHaptics.error), 'HapticFeedbackType.heavyImpact');
    });

    test(
      'selection is a selection click (chips, toggles, thresholds)',
      () async {
        expect(
          await record(CkHaptics.selection),
          'HapticFeedbackType.selectionClick',
        );
      },
    );

    test('warning is a medium impact (about to lose something)', () async {
      expect(
        await record(CkHaptics.warning),
        'HapticFeedbackType.mediumImpact',
      );
    });
  });

  group('one gesture, one tick', () {
    test('a tap and a selection in the same event fire once', () async {
      CkHaptics.selection();
      CkHaptics.tap();
      await pumpEventQueue();
      expect(calls, hasLength(1));
    });

    test('ticks in separate events each fire', () async {
      CkHaptics.selection();
      await pumpEventQueue();
      CkHaptics.selection();
      await pumpEventQueue();
      expect(calls, hasLength(2));
    });

    test('a bump after a tick in the same event still fires', () async {
      CkHaptics.selection();
      CkHaptics.confirm();
      await pumpEventQueue();
      expect(calls, hasLength(2));
    });
  });
}
