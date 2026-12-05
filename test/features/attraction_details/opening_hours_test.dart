import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';

/// 5 Jan 2026 is a Monday; `at(day, h, m)` picks a time in that week.
DateTime at(int weekday, int hour, [int minute = 0]) =>
    DateTime(2026, 1, 4 + weekday, hour, minute);

const nineToFive = [TimeRange(540, 1020)];

void main() {
  group('OpeningHoursParser', () {
    test('returns null for empty or missing input', () {
      expect(OpeningHoursParser.tryParse(null), isNull);
      expect(OpeningHoursParser.tryParse('  '), isNull);
    });

    test('parses 24/7', () {
      final hours = OpeningHoursParser.tryParse('24/7')!;
      expect(hours.isAlwaysOpen, isTrue);
    });

    test('applies a rule without days to every day', () {
      final hours = OpeningHoursParser.tryParse('09:00-17:00')!;
      for (var day = DateTime.monday; day <= DateTime.sunday; day++) {
        expect(hours.rangesOn(day), nineToFive);
      }
    });

    test('parses day ranges, lists and multiple time windows', () {
      final hours = OpeningHoursParser.tryParse(
        'Mo-Fr 09:00-12:00, 13:00-17:00; Sa,Su 10:00-14:00',
      )!;
      expect(hours.rangesOn(DateTime.wednesday), const [
        TimeRange(540, 720),
        TimeRange(780, 1020),
      ]);
      expect(hours.rangesOn(DateTime.sunday), const [TimeRange(600, 840)]);
    });

    test('wraps day ranges across the week', () {
      final hours = OpeningHoursParser.tryParse('Sa-Mo 10:00-14:00')!;
      expect(hours.rangesOn(DateTime.saturday), isNotEmpty);
      expect(hours.rangesOn(DateTime.sunday), isNotEmpty);
      expect(hours.rangesOn(DateTime.monday), isNotEmpty);
      expect(hours.rangesOn(DateTime.tuesday), isEmpty);
    });

    test('lets later rules override earlier ones, including off', () {
      final hours = OpeningHoursParser.tryParse(
        'Mo-Su 09:00-17:00; Fr 13:00-17:00; Tu off',
      )!;
      expect(hours.rangesOn(DateTime.monday), nineToFive);
      expect(hours.rangesOn(DateTime.friday), const [TimeRange(780, 1020)]);
      expect(hours.rangesOn(DateTime.tuesday), isEmpty);
    });

    test('stores past-midnight windows with an end beyond 24:00', () {
      final hours = OpeningHoursParser.tryParse('Fr 18:00-02:00')!;
      expect(hours.rangesOn(DateTime.friday), const [TimeRange(1080, 1560)]);
    });

    test('accepts 24:00 as an end time and is case-insensitive', () {
      final hours = OpeningHoursParser.tryParse('mo-su 00:00-24:00')!;
      expect(hours.isAlwaysOpen, isTrue);
    });

    test('skips holiday rules', () {
      final hours = OpeningHoursParser.tryParse('Mo-Fr 09:00-17:00; PH off')!;
      expect(hours.rangesOn(DateTime.monday), nineToFive);
    });

    test('returns null for syntax it cannot model', () {
      const unsupported = [
        'Jan-Mar Mo-Fr 09:00-17:00',
        'sunrise-sunset',
        'Mo-Fr 09:00+',
        'Mo-Fr 09:00-17:00 "by appointment"',
        'Mo-Fr 25:00-26:00',
        'Xy 09:00-17:00',
        'PH off',
      ];
      for (final text in unsupported) {
        expect(OpeningHoursParser.tryParse(text), isNull, reason: text);
      }
    });
  });

  group('OpeningHours.statusAt', () {
    final weekdays = OpeningHoursParser.tryParse(
      'Mo-Fr 09:00-17:00; Sa 10:00-14:00; Su off',
    )!;

    test('is open inside a window and reports the closing time', () {
      final status = weekdays.statusAt(at(DateTime.monday, 12));
      expect(status.isOpen, isTrue);
      expect(status.nextChange, at(DateTime.monday, 17));
    });

    test('treats the closing minute as closed', () {
      expect(weekdays.isOpenAt(at(DateTime.monday, 17)), isFalse);
      expect(weekdays.isOpenAt(at(DateTime.monday, 9)), isTrue);
    });

    test('reports the next opening later the same day', () {
      final status = weekdays.statusAt(at(DateTime.monday, 7, 30));
      expect(status.isOpen, isFalse);
      expect(status.nextChange, at(DateTime.monday, 9));
    });

    test('skips closed days to find the next opening', () {
      // Saturday after closing -> Sunday off -> Monday 09:00.
      final status = weekdays.statusAt(at(DateTime.saturday, 15));
      expect(status.isOpen, isFalse);
      expect(status.nextChange, DateTime(2026, 1, 12, 9));
    });

    test('carries a past-midnight window into the next morning', () {
      final hours = OpeningHoursParser.tryParse('Fr 18:00-02:00')!;
      final status = hours.statusAt(at(DateTime.saturday, 1));
      expect(status.isOpen, isTrue);
      expect(status.nextChange, at(DateTime.saturday, 2));
      expect(hours.isOpenAt(at(DateTime.saturday, 3)), isFalse);
    });

    test('has no next change when open around the clock', () {
      final status = OpeningHours.alwaysOpen().statusAt(at(DateTime.monday, 3));
      expect(status.isOpen, isTrue);
      expect(status.nextChange, isNull);
    });

    test('merges back-to-back windows across midnight', () {
      final hours = OpeningHoursParser.tryParse(
        'Mo 08:00-24:00; Tu 00:00-03:00',
      )!;
      final status = hours.statusAt(at(DateTime.monday, 22));
      expect(status.nextChange, at(DateTime.tuesday, 3));
    });

    test('is closed with no next change when closed all week', () {
      final hours = OpeningHours(const {});
      final status = hours.statusAt(at(DateTime.monday, 12));
      expect(status.isOpen, isFalse);
      expect(status.nextChange, isNull);
    });
  });
}
