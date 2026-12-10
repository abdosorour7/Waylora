import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';

/// Conversation state the server needs with every message (it keeps none).
class ChatSession {
  const ChatSession({
    required this.id,
    this.summary,
    this.preferences = const TripPreferences.empty(),
    this.tripDraft,
    this.missingFields = const [],
  });

  factory ChatSession.fromJson(Map<String, dynamic> json) {
    final draft = json['tripDraft'];
    return ChatSession(
      id: json['id'] as String,
      summary: json['summary'] as String?,
      preferences: TripPreferences.fromJson(
        (json['preferences'] as Map?)?.cast<String, dynamic>(),
      ),
      tripDraft: draft == null
          ? null
          : TripPlan.fromJson(_deepCast(draft) as Map<String, dynamic>),
      missingFields:
          (json['missingFields'] as List?)?.cast<String>() ?? const [],
    );
  }

  final String id;
  final String? summary;
  final TripPreferences preferences;
  final TripPlan? tripDraft;

  /// What the assistant still needs before it can plan.
  final List<String> missingFields;

  Map<String, dynamic> toJson() => {
    'id': id,
    'summary': summary,
    'preferences': preferences.toJson(),
    'tripDraft': tripDraft?.toJson(),
    'missingFields': missingFields,
  };
}

/// JSON decoded by `dart:convert` is already `Map<String, dynamic>`, but maps
/// read back from Hive may be `Map<dynamic, dynamic>`; normalise both.
Object? _deepCast(Object? value) {
  if (value is Map) {
    return {for (final e in value.entries) e.key as String: _deepCast(e.value)};
  }
  if (value is List) return [for (final v in value) _deepCast(v)];
  return value;
}
