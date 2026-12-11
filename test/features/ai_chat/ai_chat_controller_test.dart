import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/datasources/ai_chat_remote_datasource.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/repositories/chat_repository.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';

import 'fakes.dart';

/// Wires a controller to in-memory fakes and a controllable auth stream.
class Harness {
  Harness([List<Object> replies = const []]) {
    remote = FakeRemote(replies);
    final ids = TestIds();
    controller = AiChatController(
      repository: ChatRepository(
        remote: remote,
        local: local,
        newId: ids.id,
        clock: ids.now,
      ),
      trips: TripRepository(local),
      userChanges: users.stream,
      addToVisitList: (place) {
        visitList.add(place.id);
        return true;
      },
      isInVisitList: visitList.contains,
      notify: notifications.add,
    );
    controller.onStart();
  }

  final local = InMemoryChatLocalDataSource();
  late final FakeRemote remote;
  final users = StreamController<String?>();

  /// Reactive like the real VisitListController (an RxMap), so Obx sees it.
  final visitList = <String>{}.obs;
  final notifications = <String>[];
  late final AiChatController controller;

  Future<void> signIn(String? uid) async {
    users.add(uid);
    await pumpEventQueue();
    await controller.idle;
  }
}

void main() {
  setUp(() => Get.testMode = true);

  group('sign-in state', () {
    test('signed-out users see the sign-in state', () async {
      final h = Harness();
      await h.signIn(null);
      expect(h.controller.status.value, AiChatStatus.signedOut);
      expect(await h.controller.send('hi'), isFalse);
    });

    test('loads the stored conversation for the signed-in user', () async {
      final h = Harness([fixture('chat_ask_preferences.json')]);
      await h.signIn('alice');
      await h.controller.send('Plan 2 days in Cairo');
      expect(h.controller.messages, hasLength(2));

      // Sign-out wipes local data; signing back in starts empty.
      await h.signIn(null);
      expect(h.local.clearAllCalls, greaterThanOrEqualTo(1));
      expect(h.local.messages, isEmpty);
      await h.signIn('alice');
      expect(h.controller.messages, isEmpty);
    });

    test("another account never sees the previous account's chat", () async {
      final h = Harness([fixture('chat_ask_preferences.json')]);
      await h.signIn('alice');
      await h.controller.send('Plan 2 days in Cairo');
      await h.signIn('bob');
      expect(h.controller.status.value, AiChatStatus.ready);
      expect(h.controller.messages, isEmpty);
      expect(h.controller.session.value.preferences.isEmpty, isTrue);
    });
  });

  group('conversation', () {
    test('a reply updates messages, preferences and missing fields', () async {
      final h = Harness([fixture('chat_ask_preferences.json')]);
      await h.signIn('alice');
      expect(await h.controller.send('Plan 2 days in Cairo'), isTrue);

      expect(h.controller.isSending.value, isFalse);
      expect(h.controller.lastError.value, isNull);
      expect(h.controller.messages.last.role, ChatRole.assistant);
      expect(h.controller.session.value.preferences.durationDays, 2);
      expect(h.controller.session.value.missingFields, contains('budget'));
    });

    test('ignores empty and over-long messages', () async {
      final h = Harness();
      await h.signIn('alice');
      expect(await h.controller.send('   '), isFalse);
      expect(await h.controller.send('a' * 2001), isFalse);
      expect(h.remote.bodies, isEmpty);
    });

    test('detects Arabic and asks for an Arabic reply', () async {
      final h = Harness([fixture('chat_ask_preferences.json')]);
      await h.signIn('alice');
      await h.controller.send('عايز خطة يومين في القاهرة');
      expect(h.remote.bodies.single['locale'], 'ar');
      expect(localeFor('Plan a trip'), 'en');
    });

    test('an error is shown and the failed message can be retried', () async {
      final h = Harness([
        const AiChatApiException(
          'model_unavailable',
          retryAfter: Duration(seconds: 10),
        ),
        fixture('chat_ask_preferences.json'),
      ]);
      await h.signIn('alice');
      await h.controller.send('hello');

      final error = h.controller.lastError.value!;
      expect(error.code, 'model_unavailable');
      expect(errorMessageFor(error), contains('in 10 s'));
      final failed = h.controller.lastFailedMessage!;
      expect(failed.status, ChatMessageStatus.failed);

      await h.controller.retry(failed);
      expect(h.controller.lastError.value, isNull);
      expect(h.controller.lastFailedMessage, isNull);
      expect(h.remote.bodies.map((b) => b['requestId']).toSet(), {failed.id});
    });

    test('starting a new conversation clears messages and the draft', () async {
      final h = Harness([fixture('chat_trip_created.json')]);
      await h.signIn('alice');
      await h.controller.send('plan');
      expect(h.controller.tripDraft, isNotNull);
      await h.controller.startNewConversation();
      expect(h.controller.messages, isEmpty);
      expect(h.controller.tripDraft, isNull);
    });
  });

  group('trips', () {
    test('saves the draft and recognises it as saved', () async {
      final h = Harness([fixture('chat_trip_created.json')]);
      await h.signIn('alice');
      await h.controller.send('plan');
      final draft = h.controller.tripDraft!;
      expect(h.controller.isTripSaved(draft), isFalse);
      await h.controller.saveTrip(draft);
      expect(h.controller.isTripSaved(draft), isTrue);
      expect(h.controller.savedTrips.single.id, draft.id);
      expect(h.notifications.last, 'Trip saved');
    });

    test(
      'adds trip places to the Visit List, skipping ones already there',
      () async {
        final h = Harness([fixture('chat_trip_created.json')]);
        await h.signIn('alice');
        await h.controller.send('plan');
        h.visitList.add('giza_pyramids');

        final added = h.controller.addTripToVisitList(h.controller.tripDraft!);
        expect(added, 4);
        expect(h.visitList, containsAll(h.controller.tripDraft!.placeIds));
        expect(h.controller.addPlaceToVisitList('giza_pyramids'), isFalse);
      },
    );
  });

  test('resolves and adds map-database places from a received trip', () async {
    final h = Harness([fixture('chat_trip_with_map_place.json')]);
    await h.signIn('alice');
    await h.controller.send('plan');
    final trip = h.controller.tripDraft!;
    final map = trip.places.singleWhere((p) => p.externalId != null);

    expect(h.controller.places.nameOf(map.placeId), 'Blue Mosque');
    expect(h.controller.isPlaceInVisitList(map.placeId), isFalse);
    expect(h.controller.addPlaceToVisitList(map.placeId), isTrue);
    expect(h.visitList, contains(map.externalId));
    expect(h.controller.isPlaceInVisitList(map.placeId), isTrue);
  });

  test('every API error code has a readable message', () {
    for (final code in [
      'unauthenticated',
      'quota_exceeded',
      'capacity_reached',
      'model_rate_limited',
      'model_invalid_output',
      'network',
      'timeout',
      'not_configured',
      'something_new',
    ]) {
      final text = errorMessageFor(AiChatApiException(code));
      expect(text, isNotEmpty);
      expect(text, isNot(contains(code)), reason: 'raw code shown for $code');
    }
  });
}
