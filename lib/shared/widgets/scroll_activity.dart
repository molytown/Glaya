import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

/// Global "user is actively scrolling" signal. Heavy always-on effects
/// (snowfall, autoplaying video) listen to this and pause while a scroll
/// gesture is in flight, then resume when it ends.
///
/// Driven only by [UserScrollNotification] — programmatic scrolls (e.g. an
/// auto-advancing carousel) do NOT count, so ambient animations keep
/// running on their own.
final ValueNotifier<bool> isScrollingNotifier = ValueNotifier(false);

/// Wraps the app body and reports user scroll activity from any descendant
/// [Scrollable] up to [isScrollingNotifier].
class ScrollActivityListener extends StatelessWidget {
  final Widget child;

  const ScrollActivityListener({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return NotificationListener<UserScrollNotification>(
      onNotification: (n) {
        isScrollingNotifier.value = n.direction != ScrollDirection.idle;
        return false;
      },
      child: child,
    );
  }
}
