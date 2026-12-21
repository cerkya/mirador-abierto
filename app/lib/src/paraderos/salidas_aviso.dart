import 'package:core_ui/core_ui.dart';
import 'package:flutter/material.dart';

import 'paraderos_state.dart';
import 'salidas_models.dart';

/// What shows in place of the next bus while the departures load, or after
/// they could not load; nothing for any other [status].
class SalidasAviso extends StatelessWidget {
  const SalidasAviso({required this.status, this.onRetry, super.key});

  final SalidasStatus? status;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => switch (status) {
    SalidasStatus.loading => const CkSkeletonGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CkSkeletonBox(height: 56, width: 120),
          SizedBox(height: 12),
          CkSkeletonBox(height: 20),
        ],
      ),
    ),
    SalidasStatus.offline => _falla(context, salidasOfflineMessage),
    SalidasStatus.unavailable => _falla(context, salidasFailureMessage),
    _ => const SizedBox.shrink(),
  };

  Widget _falla(BuildContext context, String message) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        liveRegion: true,
        child: Text(
          message,
          style: TextStyle(
            fontSize: 17,
            height: 1.35,
            color: context.ck.textPrimary,
          ),
        ),
      ),
      const SizedBox(height: 12),
      CkButton(
        label: salidasRetry,
        icon: CkIcons.refresh,
        variant: CkButtonVariant.secondary,
        fullWidth: true,
        onPressed: onRetry,
      ),
    ],
  );
}
