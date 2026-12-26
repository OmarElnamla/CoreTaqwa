import 'package:coretaqwa/features/lessons/domain/watch_tracker.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Duration now;
  late WatchTracker tracker;

  setUp(() {
    now = Duration.zero;
    tracker = WatchTracker(clock: () => now);
  });

  void tick(double position, {bool isPlaying = true, double rate = 1}) =>
      tracker.update(position: position, isPlaying: isPlaying, rate: rate);

  /// Plays with a report every 100 ms, like the real player.
  void play(double from, double to, {double rate = 1}) {
    final ticks = ((to - from) / rate * 10).round();
    for (var i = 0; i <= ticks; i++) {
      tick(from + i * rate / 10, rate: rate);
      now += const Duration(milliseconds: 100);
    }
  }

  test('counts normal playback', () {
    play(0, 19);
    expect(tracker.take(), [(start: 0, end: 19)]);
    expect(tracker.take(), isEmpty);
  });

  test('counts playback at double speed', () {
    play(0, 60, rate: 2);
    expect(tracker.take(), [(start: 0, end: 60)]);
  });

  test('does not count skipped parts', () {
    play(0, 10);
    play(90, 100);
    expect(tracker.take(), [(start: 0, end: 10), (start: 90, end: 100)]);
  });

  test('a skip made while paused does not count, however long the pause', () {
    play(0, 10);
    tick(10, isPlaying: false);
    now += const Duration(minutes: 5);
    tick(60, isPlaying: false);
    tick(60);
    now += const Duration(milliseconds: 100);
    tick(60.1);
    expect(tracker.take(), [(start: 0, end: 10)]);
  });

  test('pausing leaves no gap', () {
    play(0, 5.4);
    tick(5.5, isPlaying: false);
    now += const Duration(seconds: 30);
    tick(5.6);
    play(5.6, 10);
    expect(tracker.take(), [(start: 0, end: 10)]);
  });

  test('late reports still count when the time really passed', () {
    tick(0);
    now += const Duration(seconds: 8);
    tick(8);
    expect(tracker.take(), [(start: 0, end: 8)]);
  });

  test('saving in the middle of playback leaves no gap', () {
    final ranges = <PlayedRange>[];
    for (var second = 0; second < 20; second++) {
      play(second.toDouble(), second + 0.9);
      ranges.addAll(tracker.take());
    }
    expect(mergeRanges(ranges), [(start: 0, end: 20)]);
  });

  test('going back does not remove or add seconds', () {
    play(0, 10);
    play(5, 8);
    expect(mergeRanges(tracker.take()), [(start: 0, end: 10)]);
  });

  test('mergeRanges joins overlapping and touching ranges', () {
    expect(
      mergeRanges([
        (start: 20, end: 30),
        (start: 0, end: 10),
        (start: 5, end: 12),
        (start: 12, end: 15),
      ]),
      [(start: 0, end: 15), (start: 20, end: 30)],
    );
  });
}
