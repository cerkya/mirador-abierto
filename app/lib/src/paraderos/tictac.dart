import 'dart:async';

import 'package:flutter/widgets.dart';

/// Rebuilds [builder] every [every] and when the app comes back to the
/// foreground, so departure minutes count down.
class Tictac extends StatefulWidget {
  const Tictac({
    required this.builder,
    this.every = const Duration(seconds: 30),
    this.onTick,
    this.onResume,
    super.key,
  });

  final WidgetBuilder builder;
  final Duration every;

  /// Called every [every].
  final VoidCallback? onTick;

  /// Called when the app comes back to the foreground.
  final VoidCallback? onResume;

  @override
  State<Tictac> createState() => _TictacState();
}

class _TictacState extends State<Tictac> with WidgetsBindingObserver {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(widget.every, (_) {
      widget.onTick?.call();
      _tick();
    });
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    widget.onResume?.call();
    _tick();
  }

  void _tick() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _timer.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}
