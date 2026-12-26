/// Whole seconds of a video, from [start] up to but not including [end].
typedef PlayedRange = ({int start, int end});

/// Works out which seconds of a video were really played.
///
/// The player reports its position about ten times a second. Movement counts
/// only when it is no faster than playback allows, so a skip is ignored.
class WatchTracker {
  WatchTracker({Duration Function()? clock})
    : _clock = clock ?? _stopwatchClock();

  static Duration Function() _stopwatchClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsed;
  }

  /// Seconds allowed on top, because reports arrive slightly unevenly.
  static const _slack = 0.5;

  final Duration Function() _clock;
  final _played = <({double start, double end})>[];
  ({double position, Duration at, double rate})? _last;

  void update({
    required double position,
    required bool isPlaying,
    required double rate,
  }) {
    final now = _clock();
    if (_last case final last?) {
      final elapsed = (now - last.at).inMilliseconds / 1000;
      final moved = position - last.position;
      if (moved > 0 && moved <= elapsed * last.rate + _slack) {
        _add(last.position, position);
      }
    }
    // While paused the rate is 0, so waiting does not earn a skip.
    _last = (position: position, at: now, rate: isPlaying ? rate : 0);
  }

  void _add(double start, double end) {
    if (_played.isNotEmpty && _played.last.end == start) {
      start = _played.removeLast().start;
    }
    _played.add((start: start, end: end));
  }

  /// Returns the ranges played since the last call.
  ///
  /// Both ends are rounded the same way, so two calls in the middle of
  /// playback leave no gap between them.
  List<PlayedRange> take() {
    final ranges = [
      for (final range in _played)
        if (range.end.round() > range.start.round())
          (start: range.start.round(), end: range.end.round()),
    ];
    // Keep a part too short to count yet, so it can still grow.
    final rest = _played.lastOrNull;
    _played.clear();
    if (rest != null && rest.end.round() == rest.start.round()) {
      _played.add(rest);
    }
    return ranges;
  }
}

/// Joins overlapping and touching ranges, to keep requests small.
List<PlayedRange> mergeRanges(Iterable<PlayedRange> ranges) {
  final sorted = ranges.toList()..sort((a, b) => a.start.compareTo(b.start));
  final merged = <PlayedRange>[];
  for (final range in sorted) {
    if (merged.isNotEmpty && range.start <= merged.last.end) {
      final last = merged.removeLast();
      merged.add((
        start: last.start,
        end: range.end > last.end ? range.end : last.end,
      ));
    } else {
      merged.add(range);
    }
  }
  return merged;
}
