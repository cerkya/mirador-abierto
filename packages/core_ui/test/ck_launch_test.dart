import 'package:core_ui/core_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// `launchUrl` has TWO failure modes and call sites only ever handled one.
///
/// It returns false when the platform declines, but it THROWS PlatformException
/// when no activity can handle the intent at all. Every call site that awaited it
/// directly could take its screen down with an unhandled async error — which is
/// exactly what happened in the identity-verification flow.
///
/// `ckLaunchUrl` collapses both into a single false so a caller's existing
/// `if (!launched)` branch is enough, and no caller can be surprised by a throw.
///
/// The `launcher` seam exists so this is testable at all: the real url_launcher
/// sits behind a pigeon channel with no stable mock, so wrapping it without a
/// seam would leave the guard permanently unverifiable.
void main() {
  final uri = Uri.parse('https://example.com/es/session/tok');

  group('ckLaunchUrl', () {
    test('returns true when the launch succeeds', () async {
      final result = await ckLaunchUrl(uri, launcher: (_, _) async => true);

      expect(result, isTrue);
    });

    test('returns false when the platform declines the launch', () async {
      final result = await ckLaunchUrl(uri, launcher: (_, _) async => false);

      expect(result, isFalse);
    });

    // The whole reason this helper exists.
    test('returns false instead of throwing a PlatformException', () async {
      final result = await ckLaunchUrl(
        uri,
        launcher: (_, _) async =>
            throw PlatformException(code: 'ACTIVITY_NOT_FOUND'),
      );

      expect(result, isFalse);
    });

    // Not just PlatformException: a caller must never have to reason about what
    // the plugin might throw on some OEM build.
    test('swallows any error type, not only PlatformException', () async {
      final result = await ckLaunchUrl(
        uri,
        launcher: (_, _) async => throw ArgumentError('unexpected'),
      );

      expect(result, isFalse);
    });

    test('defaults to an external application launch', () async {
      LaunchMode? seen;
      await ckLaunchUrl(
        uri,
        launcher: (_, mode) async {
          seen = mode;
          return true;
        },
      );

      expect(seen, LaunchMode.externalApplication);
    });

    // Coordinación opens some links in an in-app browser view, so the mode has
    // to survive the wrapper rather than being forced.
    test('passes a requested mode through unchanged', () async {
      LaunchMode? seen;
      await ckLaunchUrl(
        uri,
        mode: LaunchMode.inAppBrowserView,
        launcher: (_, mode) async {
          seen = mode;
          return true;
        },
      );

      expect(seen, LaunchMode.inAppBrowserView);
    });

    test('hands the launcher the exact uri it was given', () async {
      Uri? seen;
      await ckLaunchUrl(
        uri,
        launcher: (u, _) async {
          seen = u;
          return true;
        },
      );

      expect(seen, uri);
    });
  });
}
