import 'package:flutter_test/flutter_test.dart';
import 'package:waylora/features/ai_chat/data/datasources/ai_chat_remote_datasource.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/models/chat_session.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/repositories/chat_repository.dart';

import 'fakes.dart';

void main() {
  late InMemoryChatLocalDataSource local;
  late FakeRemote remote;
  late ChatRepository repository;

  void build(List<Object> replies) {
    final ids = TestIds();
    local = InMemoryChatLocalDataSource();
    remote = FakeRemote(replies);
    repository = ChatRepository(
      remote: remote,
      local: local,
      newId: ids.id,
      clock: ids.now,
    );
  }

  Future<ChatMessage> sendText(String text, {ChatSession? session}) async {
    final message = await repository.addUserMessage(text);
    await repository.send(
      message,
      session: session ?? repository.loadSession(),
      locale: 'en',
    );
    return message;
  }

  test('sends the message id as requestId with the stored context', () async {
    build([fixture('chat_ask_preferences.json')]);
    final message = await sendText('  Plan 2 days in Cairo  ');
    final body = remote.bodies.single;
    expect(body['requestId'], message.id);
    expect(body['message'], 'Plan 2 days in Cairo');
    expect(body['locale'], 'en');
    expect(body['context'], {
      'summary': null,
      'recentMessages': <Object>[],
      'preferences': <String, Object>{},
      'tripDraft': null,
    });
  });

  test('stores the reply and the session the server returned', () async {
    build([fixture('chat_ask_preferences.json')]);
    final message = await sendText('Plan 2 days in Cairo');

    final stored = local.loadMessages();
    expect(stored, hasLength(2));
    expect(stored.first.id, message.id);
    expect(stored.first.status, ChatMessageStatus.sent);
    expect(stored.last.role, ChatRole.assistant);
    expect(stored.last.action, 'ask_preferences');

    final session = repository.loadSession();
    expect(session.preferences.destination, 'cairo');
    expect(session.summary, 'User wants 2 days in Cairo.');
    expect(session.missingFields, contains('travelers'));
  });

  test('sends earlier turns and preferences with the next message', () async {
    build([
      fixture('chat_ask_preferences.json'),
      fixture('chat_ask_preferences.json'),
    ]);
    await sendText('Plan 2 days in Cairo');
    await sendText('We are 2 foreigners');
    final context = remote.bodies.last['context'] as Map<String, dynamic>;
    expect((context['recentMessages'] as List).map((m) => (m as Map)['role']), [
      'user',
      'assistant',
    ]);
    expect(context['preferences'], {'destination': 'cairo', 'durationDays': 2});
    expect(context['summary'], 'User wants 2 days in Cairo.');
  });

  test(
    'sends only the last ${ChatRepository.historyWindow} delivered messages',
    () async {
      build([fixture('chat_ask_preferences.json')]);
      final ids = TestIds();
      for (var i = 0; i < 20; i++) {
        await local.putMessage(
          ChatMessage(
            id: 'old-$i',
            role: i.isEven ? ChatRole.user : ChatRole.assistant,
            text: 'turn $i',
            createdAt: ids.now().subtract(const Duration(days: 1)),
            status: i == 19 ? ChatMessageStatus.failed : ChatMessageStatus.sent,
          ),
        );
      }
      await sendText('next');
      final recent =
          (remote.bodies.single['context'] as Map)['recentMessages'] as List;
      expect(recent, hasLength(ChatRepository.historyWindow));
      expect(
        (recent.last as Map)['text'],
        'turn 18',
      ); // the failed one is skipped
    },
  );

  test(
    'returns the trip draft and sends it back unchanged on the next turn',
    () async {
      final created = fixture('chat_trip_created.json');
      build([created, fixture('chat_trip_updated.json')]);
      await sendText('Plan it');
      final session = repository.loadSession();
      expect(session.tripDraft!.version, 1);

      final reply = local.loadMessages().last;
      expect(reply.tripId, session.tripDraft!.id);
      expect(reply.tripVersion, 1);

      await sendText('Swap the Coptic Museum');
      final sentDraft =
          (remote.bodies.last['context'] as Map)['tripDraft'] as Map;
      expect(sentDraft, created['tripDraft']);

      final updated = repository.loadSession().tripDraft!;
      expect(updated.version, 2);
      expect(local.loadMessages().last.changedDays, [2]);
    },
  );

  test('marks the message failed and rethrows on an API error', () async {
    build([const AiChatApiException('quota_exceeded', statusCode: 429)]);
    final message = await repository.addUserMessage('hello');
    await expectLater(
      repository.send(message, session: repository.loadSession(), locale: 'en'),
      throwsA(
        isA<AiChatApiException>().having(
          (e) => e.code,
          'code',
          'quota_exceeded',
        ),
      ),
    );
    expect(local.messages[message.id]!.status, ChatMessageStatus.failed);
    expect(local.loadMessages(), hasLength(1));
  });

  test('a retry reuses the same requestId', () async {
    build([
      const AiChatApiException('network'),
      fixture('chat_ask_preferences.json'),
    ]);
    final message = await repository.addUserMessage('hello');
    final session = repository.loadSession();
    await expectLater(
      repository.send(message, session: session, locale: 'en'),
      throwsA(isA<AiChatApiException>()),
    );
    await repository.send(
      local.messages[message.id]!,
      session: session,
      locale: 'en',
    );
    expect(remote.bodies.map((b) => b['requestId']), [message.id, message.id]);
    expect(local.messages[message.id]!.status, ChatMessageStatus.sent);
  });

  test(
    'a malformed trip in the response is reported as bad_response',
    () async {
      final broken = Map<String, dynamic>.of(fixture('chat_trip_created.json'))
        ..['tripDraft'] = {'id': 'x'};
      build([broken]);
      final message = await repository.addUserMessage('plan');
      await expectLater(
        repository.send(
          message,
          session: repository.loadSession(),
          locale: 'en',
        ),
        throwsA(
          isA<AiChatApiException>().having(
            (e) => e.code,
            'code',
            'bad_response',
          ),
        ),
      );
    },
  );

  test('saved trips are stored and deleted through TripRepository', () async {
    build([]);
    final trips = TripRepository(local);
    final trip = TripPlan.fromJson(
      fixture('chat_trip_created.json')['tripDraft'] as Map<String, dynamic>,
    );
    await trips.save(trip);
    expect(trips.isSaved(trip), isTrue);
    await trips.delete(trip.id);
    expect(trips.loadAll(), isEmpty);
  });
}
