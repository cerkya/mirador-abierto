import 'package:url_launcher/url_launcher.dart';

/// Re-exported so a caller needs ONE import to open a link. Without this every
/// call site keeps importing url_launcher for the enum, which leaves the
/// unguarded `launchUrl` in scope right next to the guarded wrapper — and the
/// next person reaches for the wrong one.
export 'package:url_launcher/url_launcher.dart' show LaunchMode;

/// The launch call [ckLaunchUrl] delegates to. Injected only by tests.
typedef CkUrlLauncher = Future<bool> Function(Uri uri, LaunchMode mode);

/// Open [url], reporting failure instead of throwing.
///
/// `launchUrl` has TWO failure modes and call sites only ever handled one: it
/// returns false when the platform declines, but it THROWS `PlatformException`
/// when no activity can handle the intent at all. Awaited directly inside a bloc
/// listener or a button callback, that throw escapes as an unhandled async error
/// and takes the screen down instead of showing a message.
///
/// This collapses both into a single `false`, so a caller's existing
/// `if (!launched)` branch is all that is needed and no caller has to reason
/// about what the plugin might throw on some OEM build.
///
/// Every error type is swallowed, not just `PlatformException` — the contract
/// callers want is "did it open, yes or no", and a wrapper that still leaked
/// some exceptions would leave them writing the try/catch anyway.
///
/// [launcher] exists so this guard is testable: the real url_launcher sits
/// behind a pigeon channel with no stable mock, so wrapping it without a seam
/// would make the guard permanently unverifiable. Production never passes it.
Future<bool> ckLaunchUrl(
  Uri url, {
  LaunchMode mode = LaunchMode.externalApplication,
  CkUrlLauncher? launcher,
}) async {
  final launch = launcher ?? (uri, m) => launchUrl(uri, mode: m);

  try {
    return await launch(url, mode);
  } catch (_) {
    return false;
  }
}
