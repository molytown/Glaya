import 'dart:async';

import 'package:flutter/widgets.dart';

/// Global "user is actively scrolling" signal. Heavy always-on effects
/// (snowfall, autoplaying video) listen to this and pause while a scroll
/// gesture is in flight, then resume ~600ms after it ends.
final ValueNotifier<bool> isScrollingNotifier = ValueNotifier(false);

/// Wraps the app body and reports scroll activity from any descendant
/// [Scrollable] up to [isScrollingNotifier].
class ScrollActivityListener extends StatefulWidget {
  final Widget child;

  const ScrollActivityListener({super.key, required this.child});

  @override
  State<ScrollActivityListener> createState() => _ScrollActivityListenerState();
}

class _ScrollActivityListenerState extends State<ScrollActivityListener> {
  Timer? _idleTimer;

  void _onScroll(ScrollNotification notification) {
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification ||
        notification is UserScrollNotification) {
      if (!isScrollingNotifier.value) {
        isScrollingNotifier.value = true;
      }
    }
    // Any scroll activity resets the idle countdown — covers flings that
    // keep emitting updates and momentum that outlasts the finger.
    _idleTimer?.cancel();
    _idleTimer = Timer(const Duration(milliseconds: 600), () {
      isScrollingNotifier.value = false;
    });
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        _onScroll(n);
        return false;
      },
      child: widget.child,
    );
  }
}
