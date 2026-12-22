import 'package:flutter/foundation.dart';

/// google_maps_flutter only has Android, iOS and Web implementations.
/// On desktop platforms (macOS/Windows/Linux) the GoogleMap widget throws
/// at build time, so map UI must be replaced with a fallback there.
bool get isMapSupportedPlatform {
  if (kIsWeb) return true;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS;
}
