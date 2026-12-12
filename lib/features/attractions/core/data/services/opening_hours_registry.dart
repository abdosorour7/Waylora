import 'package:waylora/features/attraction_details/data/models/opening_hours.dart';
import 'package:waylora/features/attraction_details/data/parsers/opening_hours_parser.dart';

/// App-wide in-memory registry of parsed opening hours keyed by attraction ID.
class OpeningHoursRegistry {
  OpeningHoursRegistry._();

  static final Map<String, OpeningHours> _schedulesById =
  <String, OpeningHours>{};

  static void registerRaw(String attractionId, String? rawHours) {
    if (attractionId.isEmpty || rawHours == null || rawHours.trim().isEmpty) {
      return;
    }
    final parsed = OpeningHoursParser.tryParse(rawHours);
    if (parsed != null) {
      _schedulesById[attractionId] = parsed;
    }
  }

  static void register(String attractionId, OpeningHours? hours) {
    if (attractionId.isEmpty || hours == null) return;
    _schedulesById[attractionId] = hours;
  }

  /// Evaluates live open/closed status at [at], or returns `null` when no
  /// parsed schedule is registered for [attractionId].
  static bool? isOpenAt(String attractionId, DateTime at) {
    final hours = _schedulesById[attractionId];
    if (hours == null) return null;
    return hours.isOpenAt(at);
  }
}