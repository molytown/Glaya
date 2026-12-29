import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// Helper class for responsive design decisions
class ResponsiveHelper {
  /// Returns true if the current screen width indicates a tablet device
  /// Uses 600px as the breakpoint (Material Design standard)
  static bool isTablet(BuildContext context) {
    return MediaQuery.of(context).size.width >= 600;
  }

  /// Returns true if the current screen width indicates a desktop device.
  /// Desktop gets the React-style web UI (top navbar, grid homepage, no
  /// mobile bottom nav / app header / footer).
  ///
  /// Gated to actual desktop/web platforms: iPad screens can exceed 1024px
  /// in landscape but must keep the touch UI, not the desktop layout.
  /// Android tablets are the exception — at tablet-class size (shortestSide
  /// >= 600dp) and >=1024px width they get the desktop layout too.
  static bool isDesktop(BuildContext context) {
    final size = MediaQuery.of(context).size;
    if (kIsWeb) return size.width >= 1024;
    final p = defaultTargetPlatform;
    if (p == TargetPlatform.macOS ||
        p == TargetPlatform.windows ||
        p == TargetPlatform.linux) {
      return size.width >= 1024;
    }
    if (p == TargetPlatform.android) {
      return size.shortestSide >= 600 && size.width >= 1024;
    }
    return false;
  }

  /// Returns true if the current screen width indicates a mobile device
  static bool isMobile(BuildContext context) {
    return MediaQuery.of(context).size.width < 600;
  }

  /// Returns the number of columns to use for a grid layout based on screen width
  static int gridColumns(BuildContext context) {
    final width = MediaQuery.of(context).size.width;
    if (width >= 1200) return 4;
    if (width >= 900) return 3;
    if (width >= 600) return 2;
    return 1;
  }
}
