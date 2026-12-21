import 'i_analytics_service.dart';

/// The raw analytics SDK, wrapped by `ConsentGatedAnalyticsService`. Callers
/// use [IAnalyticsService]; only the consent gate talks to this.
abstract interface class IAnalyticsSdk implements IAnalyticsService {
  Future<void> optIn();

  Future<void> optOut();
}
