/// A daily opening window in minutes after midnight.
///
/// [endMinute] can exceed 1440 for windows that run past midnight
/// (`18:00-02:00` is stored as 1080..1560).
class TimeRange {
  const TimeRange(this.startMinute, this.endMinute)
    : assert(startMinute >= 0 && startMinute < endMinute);

  static const int minutesPerDay = 24 * 60;

  final int startMinute;
  final int endMinute;

  @override
  bool operator ==(Object other) =>
      other is TimeRange &&
      other.startMinute == startMinute &&
      other.endMinute == endMinute;

  @override
  int get hashCode => Object.hash(startMinute, endMinute);

  @override
  String toString() => 'TimeRange($startMinute-$endMinute)';
}

/// Whether a place is open at a moment, and when that changes next.
class OpeningStatus {
  const OpeningStatus({required this.isOpen, this.nextChange});

  final bool isOpen;

  /// When the place closes (if open) or opens (if closed). `null` when it
  /// does not change within the coming week: open 24/7 or closed all week.
  final DateTime? nextChange;
}

/// A weekly opening schedule.
///
/// Days are keyed by [DateTime.monday]..[DateTime.sunday]. A day with no
/// ranges is closed.
class OpeningHours {
  OpeningHours(Map<int, List<TimeRange>> week)
    : _week = {
        for (var day = DateTime.monday; day <= DateTime.sunday; day++)
          day: List.unmodifiable(week[day] ?? const <TimeRange>[]),
      };

  /// Open around the clock, every day.
  factory OpeningHours.alwaysOpen() => OpeningHours({
    for (var day = DateTime.monday; day <= DateTime.sunday; day++)
      day: const [TimeRange(0, TimeRange.minutesPerDay)],
  });

  final Map<int, List<TimeRange>> _week;

  /// How far ahead [statusAt] looks for the next change.
  static const int _lookAheadDays = 8;

  List<TimeRange> rangesOn(int weekday) => _week[weekday]!;

  bool get isAlwaysOpen => _week.values.every(
    (ranges) => ranges.any(
      (r) => r.startMinute == 0 && r.endMinute >= TimeRange.minutesPerDay,
    ),
  );

  bool get isClosedAllWeek => _week.values.every((ranges) => ranges.isEmpty);

  bool isOpenAt(DateTime time) => statusAt(time).isOpen;

  OpeningStatus statusAt(DateTime time) {
    if (isClosedAllWeek) return const OpeningStatus(isOpen: false);

    final intervals = _intervalsAround(time);
    for (final interval in intervals) {
      if (!time.isBefore(interval.start) && time.isBefore(interval.end)) {
        // Merged across the whole window: it does not close this week.
        final closesThisWeek = interval.end.isBefore(
          _dayStart(time, _lookAheadDays),
        );
        return OpeningStatus(
          isOpen: true,
          nextChange: closesThisWeek ? interval.end : null,
        );
      }
    }

    for (final interval in intervals) {
      if (interval.start.isAfter(time)) {
        return OpeningStatus(isOpen: false, nextChange: interval.start);
      }
    }
    return const OpeningStatus(isOpen: false);
  }

  /// Concrete open intervals from yesterday through the look-ahead window,
  /// sorted, with touching intervals merged (so `Mo 00:00-24:00` followed by
  /// `Tu 00:00-24:00` reads as one stretch).
  List<_Interval> _intervalsAround(DateTime time) {
    final raw = <_Interval>[
      for (var offset = -1; offset <= _lookAheadDays; offset++)
        for (final range in rangesOn(_dayStart(time, offset).weekday))
          _Interval(
            _atMinute(_dayStart(time, offset), range.startMinute),
            _atMinute(_dayStart(time, offset), range.endMinute),
          ),
    ]..sort((a, b) => a.start.compareTo(b.start));

    final merged = <_Interval>[];
    for (final interval in raw) {
      if (merged.isNotEmpty && !interval.start.isAfter(merged.last.end)) {
        final last = merged.removeLast();
        merged.add(
          _Interval(
            last.start,
            interval.end.isAfter(last.end) ? interval.end : last.end,
          ),
        );
      } else {
        merged.add(interval);
      }
    }
    return merged;
  }

  static DateTime _dayStart(DateTime time, int offsetDays) =>
      DateTime(time.year, time.month, time.day + offsetDays);

  // DateTime normalises minute overflow, so 1560 lands at 02:00 next day.
  static DateTime _atMinute(DateTime dayStart, int minute) =>
      DateTime(dayStart.year, dayStart.month, dayStart.day, 0, minute);

  @override
  bool operator ==(Object other) {
    if (other is! OpeningHours) return false;
    for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
      final a = rangesOn(day);
      final b = other.rangesOn(day);
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (a[i] != b[i]) return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(_week.values.expand((r) => r));
}

class _Interval {
  const _Interval(this.start, this.end);

  final DateTime start;
  final DateTime end;
}
