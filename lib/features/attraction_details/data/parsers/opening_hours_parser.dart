import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';

/// Parses the OpenStreetMap `opening_hours` format that Geoapify returns.
///
/// Supports the weekly subset that covers almost every attraction:
///
/// * `24/7`
/// * rules separated by `;` (later rules override earlier ones per day)
/// * day selectors: `Mo`, `Mo-Fr`, `Sa-Mo` (wraps), `Mo,We,Fr`
/// * times: `09:00-17:00`, several per day, `24:00`, past midnight
///   (`18:00-02:00`)
/// * `off` / `closed`
/// * public/school holiday rules (`PH`, `SH`) are skipped
///
/// Anything outside that subset (months, week numbers, sunrise, comments,
/// open ends) returns `null` so callers can show the raw text instead of
/// guessing wrong hours.
abstract final class OpeningHoursParser {
  static const Map<String, int> _days = {
    'mo': DateTime.monday,
    'tu': DateTime.tuesday,
    'we': DateTime.wednesday,
    'th': DateTime.thursday,
    'fr': DateTime.friday,
    'sa': DateTime.saturday,
    'su': DateTime.sunday,
  };
  static const Set<String> _holidays = {'ph', 'sh'};
  static const Set<String> _closedWords = {'off', 'closed'};

  // Optional day selector (two-letter tokens joined by `-` or `,`), then
  // whatever follows. `\b` keeps "off" from reading as the day "of".
  static final RegExp _rule = RegExp(
    r'^([a-z]{2}\b(?:\s*[-,]\s*[a-z]{2}\b)*)?\s*(.*)$',
  );
  static final RegExp _timeRange = RegExp(
    r'^(\d{1,2}):(\d{2})-(\d{1,2}):(\d{2})$',
  );

  static OpeningHours? tryParse(String? raw) {
    final input = raw?.trim().toLowerCase() ?? '';
    if (input.isEmpty) return null;
    if (input == '24/7') return OpeningHours.alwaysOpen();

    final week = <int, List<TimeRange>>{};
    var appliedAnyRule = false;

    for (final rule in input.split(RegExp(r';|\|\|'))) {
      final trimmed = rule.trim();
      if (trimmed.isEmpty) continue;

      final match = _rule.firstMatch(trimmed);
      if (match == null) return null;

      final days = _parseDays(match.group(1));
      if (days == null) return null;
      if (days.isEmpty) continue; // Holiday-only rule.

      final ranges = _parseTimes(match.group(2)!.trim());
      if (ranges == null) return null;

      for (final day in days) {
        week[day] = ranges;
      }
      appliedAnyRule = true;
    }

    return appliedAnyRule ? OpeningHours(week) : null;
  }

  /// `null` when the selector is not understood; empty when it only names
  /// holidays; every day when there is no selector.
  static Set<int>? _parseDays(String? selector) {
    if (selector == null) return _days.values.toSet();

    final days = <int>{};
    for (final part in selector.replaceAll(' ', '').split(',')) {
      if (_holidays.contains(part)) continue;

      final bounds = part.split('-');
      if (bounds.length == 1) {
        final day = _days[bounds.first];
        if (day == null) return null;
        days.add(day);
      } else if (bounds.length == 2) {
        final from = _days[bounds[0]];
        final to = _days[bounds[1]];
        if (from == null || to == null) return null;
        // Walk forward with wrap-around, so `Sa-Mo` is Sa, Su, Mo.
        for (var day = from; ; day = day % 7 + 1) {
          days.add(day);
          if (day == to) break;
        }
      } else {
        return null;
      }
    }
    return days;
  }

  static List<TimeRange>? _parseTimes(String text) {
    if (_closedWords.contains(text)) return const [];
    if (text.isEmpty) return null;

    final ranges = <TimeRange>[];
    for (final part in text.replaceAll(' ', '').split(',')) {
      final match = _timeRange.firstMatch(part);
      if (match == null) return null;

      final start = _minutes(match.group(1)!, match.group(2)!);
      var end = _minutes(match.group(3)!, match.group(4)!);
      if (start == null || end == null) return null;
      if (start >= TimeRange.minutesPerDay) return null;
      if (end <= start) end += TimeRange.minutesPerDay;

      ranges.add(TimeRange(start, end));
    }
    ranges.sort((a, b) => a.startMinute.compareTo(b.startMinute));
    return List.unmodifiable(ranges);
  }

  static int? _minutes(String hours, String minutes) {
    final h = int.parse(hours);
    final m = int.parse(minutes);
    if (m >= 60 || h > 24 || (h == 24 && m > 0)) return null;
    return h * 60 + m;
  }
}
