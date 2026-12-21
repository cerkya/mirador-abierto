
/// Product analytics abstraction.
///
/// Implementations must be safe no-ops when analytics is disabled
/// (no API key at build time) and must never throw into caller code.
abstract interface class IAnalyticsService {
  /// True when an API key was provided at build time.
  bool get enabled;

  /// Initialize the underlying SDK. No-op when [enabled] is false.
  Future<void> init();

  /// Associate subsequent events with [userId].
  ///
  /// [properties] become person properties. NEVER pass phone, email, or name.
  Future<void> identify(String userId, {Map<String, Object>? properties});

  /// Record a product event.
  Future<void> capture(String event, {Map<String, Object>? properties});

  /// Clear identity on sign-out / session expiry.
  Future<void> reset();
}
