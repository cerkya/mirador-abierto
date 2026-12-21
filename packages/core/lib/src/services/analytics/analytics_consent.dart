import 'package:flutter/widgets.dart';
import 'package:posthog_flutter/posthog_flutter.dart';

/// The stored answer to the analytics prompt. No value means the user has not
/// answered yet, which counts as not accepted.
enum AnalyticsConsent { granted, denied }

/// The user's choice about product analytics (Ley 1581). Nothing is sent to
/// PostHog until [choice] is [AnalyticsConsent.granted].
abstract interface class IAnalyticsConsent {
  /// True when an analytics key was built in, so the choice means something.
  bool get available;

  /// The persisted choice, or null when the user never answered.
  AnalyticsConsent? get choice;

  /// True while events actually reach PostHog.
  bool get collecting;

  /// Emits [choice] after every change.
  Stream<AnalyticsConsent?> get changes;

  Future<void> grant();

  Future<void> deny();
}

/// Whether a `$screen` for [route] may reach PostHog under [consent].
bool allowsScreenView(IAnalyticsConsent consent, Route<dynamic>? route) =>
    consent.collecting && defaultPostHogRouteFilter(route);

/// A [PosthogObserver] that drops every `$screen` while [consent] is not
/// collecting. It calls `Posthog().screen` directly, outside the service.
PosthogObserver consentGatedPosthogObserver(IAnalyticsConsent consent) =>
    PosthogObserver(routeFilter: (route) => allowsScreenView(consent, route));
