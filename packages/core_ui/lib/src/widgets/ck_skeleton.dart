import 'package:flutter/material.dart';

import '../resources/ck_motion.dart';
import '../resources/ck_scheme.dart';

/// A single pulsing placeholder box. Wrap several in a [CkSkeletonGroup] so
/// they share one pulse controller. Respects reduced motion (holds a static,
/// fully-opaque frame instead of pulsing).
///
/// Colors come from `context.ck.surfaceSunken`, so it renders correctly in
/// light AND dark. Prefer [CkSkeletonList] for list placeholders and
/// [CkSkeletonGroup] to compose bespoke silhouettes.
class CkSkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const CkSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 6,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: context.ck.surfaceSunken,
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Wraps skeleton content in a shared pulse (opacity 0.45↔1). Reduced motion
/// holds a static frame. Use this once around a silhouette of [CkSkeletonBox]es
/// rather than pulsing each box independently.
class CkSkeletonGroup extends StatefulWidget {
  final Widget child;

  const CkSkeletonGroup({super.key, required this.child});

  @override
  State<CkSkeletonGroup> createState() => _CkSkeletonGroupState();
}

class _CkSkeletonGroupState extends State<CkSkeletonGroup>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: CkMotion.pulse,
  );

  late final Animation<double> _opacity = Tween<double>(
    begin: 0.45,
    end: 1,
  ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));

  @override
  void initState() {
    super.initState();
    // Deferred so MediaQuery (reduced-motion) is available. Reduced motion:
    // hold a static frame instead of pulsing.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (context.ckReduceMotion) {
        _controller.value = 1;
      } else {
        _controller.repeat(reverse: true);
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return FadeTransition(opacity: _opacity, child: widget.child);
  }
}

/// Generic list-placeholder: [count] rows, each an avatar + two title lines,
/// pulsing as a group. A sensible default for most list initial-load states.
/// Pass [itemBuilder] for a bespoke row silhouette.
class CkSkeletonList extends StatelessWidget {
  final int count;
  final EdgeInsetsGeometry padding;
  final double spacing;

  /// Optional bespoke row. When null, a default avatar + two-line row is used.
  final IndexedWidgetBuilder? itemBuilder;

  const CkSkeletonList({
    super.key,
    this.count = 5,
    this.padding = const EdgeInsets.fromLTRB(20, 12, 20, 6),
    this.spacing = 16,
    this.itemBuilder,
  });

  @override
  Widget build(BuildContext context) {
    return CkSkeletonGroup(
      child: Padding(
        padding: padding,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < count; i++) ...[
                itemBuilder?.call(context, i) ?? const _DefaultRow(),
                if (i != count - 1) SizedBox(height: spacing),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _DefaultRow extends StatelessWidget {
  const _DefaultRow();

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const CkSkeletonBox(width: 44, height: 44, radius: 999),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: const [
              CkSkeletonBox(width: double.infinity, height: 13),
              SizedBox(height: 8),
              CkSkeletonBox(width: 140, height: 11),
            ],
          ),
        ),
      ],
    );
  }
}

/// A card-shaped placeholder for detail screens (title + several body lines).
class CkSkeletonCard extends StatelessWidget {
  final EdgeInsetsGeometry padding;

  const CkSkeletonCard({super.key, this.padding = const EdgeInsets.all(20)});

  @override
  Widget build(BuildContext context) {
    return CkSkeletonGroup(
      child: Padding(
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                CkSkeletonBox(width: 52, height: 52, radius: 999),
                SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      CkSkeletonBox(width: double.infinity, height: 15),
                      SizedBox(height: 8),
                      CkSkeletonBox(width: 120, height: 12),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            const CkSkeletonBox(width: double.infinity, height: 13),
            const SizedBox(height: 10),
            const CkSkeletonBox(width: double.infinity, height: 13),
            const SizedBox(height: 10),
            const FractionallySizedBox(
              widthFactor: 0.7,
              child: CkSkeletonBox(width: double.infinity, height: 13),
            ),
            const SizedBox(height: 24),
            const CkSkeletonBox(width: double.infinity, height: 44, radius: 12),
          ],
        ),
      ),
    );
  }
}

/// Form-shaped placeholder: [fields] label + input pairs and a full-width
/// action button, pulsing as one group. The form counterpart of
/// [CkSkeletonList] / [CkSkeletonCard] for screens whose loaded state is a
/// column of inputs (a spinner would be swapped for a layout of a different
/// shape once the data lands). Non-scrolling by design: it is a placeholder,
/// and it must not fight the screen's own scroll view once content arrives.
class CkSkeletonForm extends StatelessWidget {
  final int fields;
  final EdgeInsetsGeometry padding;

  const CkSkeletonForm({
    super.key,
    this.fields = 4,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 24),
  });

  @override
  Widget build(BuildContext context) {
    return CkSkeletonGroup(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        padding: padding,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (var i = 0; i < fields; i++) ...[
              const CkSkeletonBox(width: 110, height: 11),
              const SizedBox(height: 8),
              const CkSkeletonBox(height: 48, radius: 12),
              const SizedBox(height: 20),
            ],
            const SizedBox(height: 4),
            const CkSkeletonBox(height: 48, radius: 12),
          ],
        ),
      ),
    );
  }
}
