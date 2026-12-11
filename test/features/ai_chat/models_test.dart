import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/models/chat_session.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';
import 'package:waylora/features/ai_chat/data/place_catalog.dart';
import 'package:waylora/features/ai_chat/data/repositories/chat_repository.dart';

import 'fakes.dart';

void main() {
  group('TripPlan', () {
    final json =
        fixture('chat_trip_created.json')['tripDraft'] as Map<String, dynamic>;

    test('parses a real server trip', () {
      final trip = TripPlan.fromJson(json);
      expect(trip.durationDays, 2);
      expect(trip.days, hasLength(2));
      expect(trip.placeIds.first, 'egyptian_museum');
      final museum = trip.days.first.activities.first;
      expect(museum.estimatedCost, 1100);
      expect(museum.verificationStatus, 'verified');
      expect(museum.endTime, '12:00');
      expect(trip.costSummary.fitsBudget, isNull);
      expect(trip.costSummary.unknownCostPlaceIds, contains('coptic_museum'));
    });

    test('keeps unknown prices as null, never zero', () {
      final trip = TripPlan.fromJson(json);
      final coptic = trip.days[1].activities.firstWhere(
        (a) => a.placeId == 'coptic_museum',
      );
      expect(coptic.estimatedCost, isNull);
    });

    test('sends back exactly what the server sent', () {
      final trip = TripPlan.fromJson(json);
      expect(jsonEncode(trip.toJson()), jsonEncode(json));
    });

    test('rejects a map that is not a trip', () {
      expect(
        () => TripPlan.fromJson({'id': 'x'}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  test('ChatSession survives a storage round trip with its draft', () {
    final draft = TripPlan.fromJson(
      fixture('chat_trip_created.json')['tripDraft'] as Map<String, dynamic>,
    );
    final session = ChatSession(
      id: 's1',
      summary: 'Two days',
      preferences: const TripPreferences({'travelers': 2}),
      tripDraft: draft,
      missingFields: const ['budget'],
    );
    final restored = ChatSession.fromJson(
      jsonDecode(jsonEncode(session.toJson())) as Map<String, dynamic>,
    );
    expect(restored.tripDraft!.id, draft.id);
    expect(restored.preferences.travelers, 2);
    expect(restored.missingFields, ['budget']);
  });

  test('ChatMessage round trip keeps trip links and status', () {
    final message = ChatMessage(
      id: 'm1',
      role: ChatRole.assistant,
      text: 'Done',
      createdAt: DateTime(2026, 12, 10),
      action: 'trip_updated',
      tripId: 't1',
      tripVersion: 2,
      changedDays: const [2],
      sources: const [SourceRef(placeId: 'giza_pyramids', url: 'https://x')],
    );
    final restored = ChatMessage.fromJson(
      jsonDecode(jsonEncode(message.toJson())) as Map<String, dynamic>,
    );
    expect(restored.tripVersion, 2);
    expect(restored.changedDays, [2]);
    expect(restored.sources.single.placeId, 'giza_pyramids');
  });

  test('TripPreferences labels', () {
    const prefs = TripPreferences({
      'destination': 'cairo',
      'durationDays': 3,
      'travelers': 1,
      'budget': 12500,
      'currency': 'EGP',
      'budgetScope': 'per_person',
      'limitWalking': true,
    });
    expect(prefs.labels, [
      'Cairo',
      '3 days',
      '1 traveler',
      '12,500 EGP / person',
      'Less walking',
    ]);
  });

  test('PlaceCatalog resolves every place the backend can plan', () {
    final catalog = PlaceCatalog();
    for (final name in ['chat_trip_created.json', 'chat_trip_updated.json']) {
      final trip = TripPlan.fromJson(
        fixture(name)['tripDraft'] as Map<String, dynamic>,
      );
      for (final id in trip.placeIds) {
        expect(catalog.find(id), isNotNull, reason: id);
      }
    }
    expect(catalog.nameOf('unknown_place'), 'Unknown Place');
  });

  test('PlaceCatalog shows map-database places from a trip', () {
    final trip = TripPlan.fromJson(
      fixture('chat_trip_with_map_place.json')['tripDraft']
          as Map<String, dynamic>,
    );
    final map = trip.places.singleWhere((p) => p.externalId != null);
    final catalog = PlaceCatalog();
    expect(catalog.find(map.placeId), isNull);

    catalog.remember(trip.places);
    final place = catalog.find(map.placeId)!;
    expect(place.name, 'Blue Mosque');
    expect(
      place.id,
      map.externalId,
      reason: 'details and Visit List use the map database id',
    );
    expect(catalog.attractionIdOf(map.placeId), map.externalId);
    expect(catalog.attractionIdOf('khan_el_khalili'), 'khan_el_khalili');
    expect(trip.costSummary.unknownCostPlaceIds, [map.placeId]);
  });

  test('TripPlan without places (saved before the field) still parses', () {
    final json = Map<String, dynamic>.of(
      fixture('chat_trip_created.json')['tripDraft'] as Map<String, dynamic>,
    )..remove('places');
    expect(TripPlan.fromJson(json).places, isEmpty);
  });

  test('uuidV4 produces valid version 4 UUIDs', () {
    final pattern = RegExp(
      r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
    );
    final ids = List.generate(50, (_) => uuidV4());
    expect(ids.every(pattern.hasMatch), isTrue);
    expect(ids.toSet(), hasLength(50));
  });
}
