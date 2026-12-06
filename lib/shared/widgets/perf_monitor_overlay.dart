import 'dart:async';
import 'dart:ui' show FramePhase;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Debug-only frame monitor. Shows live FPS, worst frame time, and counts
/// of janky/stuttered/frozen frames in a small overlay, and prints console
/// warnings for severe frames so scroll hitches can be attributed to the
/// UI (build) thread vs the raster thread.
///
/// Mount inside a Stack, gated by `kDebugMode`.
class PerfMonitorOverlay extends StatefulWidget {
  const PerfMonitorOverlay({super.key});

  @override
  State<PerfMonitorOverlay> createState() => _PerfMonitorOverlayState();
}

class _PerfMonitorOverlayState extends State<PerfMonitorOverlay> {
  static const _window = Duration(seconds: 3);

  final List<FrameTiming> _frames = [];
  int? _lastTimestampUs;
  Timer? _refreshTimer;

  int _jankCount = 0;
  int _stutterCount = 0;
  int _freezeCount = 0;
  double _fps = 0;
  double _worstMs = 0;
  double _vsyncIntervalMs = 16.7;
  Color _fpsColor = Colors.greenAccent;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _refreshTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      _frames.add(t);

      // Freeze/stuck detection: gap between consecutive vsyncs far beyond
      // the display's frame interval means the pipeline was blocked.
      final tsUs = t.timestampInMicroseconds(FramePhase.vsyncStart);
      if (_lastTimestampUs != null) {
        final gapMs = (tsUs - _lastTimestampUs!) / 1000.0;
        if (gapMs > 250) {
          _freezeCount++;
          debugPrint(
              'PERF FREEZE: ${gapMs.toStringAsFixed(0)}ms gap between frames');
        }
      }
      _lastTimestampUs = tsUs;

      final spanMs = t.totalSpan.inMicroseconds / 1000.0;
      if (spanMs > 120) {
        final buildMs = t.buildDuration.inMicroseconds / 1000.0;
        final rasterMs = t.rasterDuration.inMicroseconds / 1000.0;
        debugPrint(
          'PERF STUTTER: ${spanMs.toStringAsFixed(1)}ms frame '
          '(build ${buildMs.toStringAsFixed(1)}ms, '
          'raster ${rasterMs.toStringAsFixed(1)}ms) — '
          '${buildMs > rasterMs ? "UI thread" : "raster/GPU"} bottleneck',
        );
      }
    }

    // Prune to the rolling window.
    if (timings.isNotEmpty) {
      final cutoffUs = timings.last.timestampInMicroseconds(
              FramePhase.vsyncStart) -
          _window.inMicroseconds;
      _frames.removeWhere((f) =>
          f.timestampInMicroseconds(FramePhase.vsyncStart) < cutoffUs);
    }

    _computeStats();
  }

  void _computeStats() {
    if (_frames.isEmpty) return;

    // Estimate vsync interval from the smallest inter-frame delta in the
    // window (works for both 60Hz and 120Hz panels).
    double? minDelta;
    for (var i = 1; i < _frames.length; i++) {
      final d = (_frames[i].timestampInMicroseconds(FramePhase.vsyncStart) -
              _frames[i - 1]
                  .timestampInMicroseconds(FramePhase.vsyncStart)) /
          1000.0;
      if (d >= 3 && (minDelta == null || d < minDelta)) minDelta = d;
    }
    if (minDelta != null) {
      _vsyncIntervalMs = minDelta.clamp(4.0, 20.0);
    }

    final nowUs = _frames.last.timestampInMicroseconds(FramePhase.vsyncStart);
    final oneSecAgoUs = nowUs - const Duration(seconds: 1).inMicroseconds;
    var fpsCount = 0;
    var jank = 0;
    var stutter = 0;
    var worst = 0.0;

    for (final f in _frames) {
      if (f.timestampInMicroseconds(FramePhase.vsyncStart) >= oneSecAgoUs) {
        fpsCount++;
      }
      final spanMs = f.totalSpan.inMicroseconds / 1000.0;
      if (spanMs > worst) worst = spanMs;
      if (spanMs > _vsyncIntervalMs * 2) jank++;
      if (spanMs > _vsyncIntervalMs * 4) stutter++;
    }

    _fps = fpsCount.toDouble();
    _worstMs = worst;
    _jankCount = jank;
    _stutterCount = stutter;
    _fpsColor = _fps >= 55
        ? Colors.greenAccent
        : _fps >= 30
            ? Colors.orangeAccent
            : Colors.redAccent;
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Container(
        margin: const EdgeInsets.all(8),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.65),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(color: Colors.white24),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'FPS ${_fps.toStringAsFixed(0)}',
              style: TextStyle(
                  color: _fpsColor,
                  fontSize: 11,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace'),
            ),
            Text(
              'worst ${_worstMs.toStringAsFixed(0)}ms',
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontFamily: 'monospace'),
            ),
            Text(
              'jank $_jankCount  stutter $_stutterCount  freeze $_freezeCount',
              style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 10,
                  fontFamily: 'monospace'),
            ),
          ],
        ),
      ),
    );
  }
}
