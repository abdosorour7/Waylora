import 'dart:math';

import 'package:waylora/features/ai_chat/data/datasources/ai_chat_remote_datasource.dart';
import 'package:waylora/features/ai_chat/data/datasources/chat_local_datasource.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/models/chat_session.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/models/trip_preferences.dart';

/// Conversation logic on the device: builds the context the stateless server
/// needs, and stores every message and reply locally.
class ChatRepository {
  ChatRepository({
    required this._remote,
    required this._local,
    String Function()? newId,
    DateTime Function()? clock,
  }) : _newId = newId ?? uuidV4,
       _clock = clock ?? DateTime.now;

  /// Messages sent as context; matches the server's limit.
  static const int historyWindow = 12;
  static const int maxMessageChars = 2000;

  final AiChatRemoteDataSource _remote;
  final ChatLocalDataSource _local;
  final String Function() _newId;
  final DateTime Function() _clock;

  Future<void> openFor(String uid) => _local.openFor(uid);
  Future<void> clearAll() => _local.clearAll();

  ChatSession loadSession() =>
      _local.loadSession() ?? ChatSession(id: _newId());

  List<ChatMessage> loadMessages() => _local.loadMessages();

  Future<ChatSession> startNewConversation() async {
    await _local.clearConversation();
    final session = ChatSession(id: _newId());
    await _local.saveSession(session);
    return session;
  }

  /// Stores a new user message in the `sending` state.
  Future<ChatMessage> addUserMessage(String text) async {
    final message = ChatMessage(
      id: _newId(),
      role: ChatRole.user,
      text: text.trim(),
      createdAt: _clock(),
      status: ChatMessageStatus.sending,
    );
    await _local.putMessage(message);
    return message;
  }

  /// Sends [message] (new or a retry; its id is the `requestId`).
  ///
  /// On success stores the reply and the updated session and returns both;
  /// on failure marks the message `failed` and rethrows
  /// [AiChatApiException].
  Future<({ChatMessage reply, ChatSession session})> send(
    ChatMessage message, {
    required ChatSession session,
    required String locale,
  }) async {
    await _local.putMessage(
      message.copyWith(status: ChatMessageStatus.sending),
    );
    final history = _local
        .loadMessages()
        .where((m) => m.id != message.id && m.status == ChatMessageStatus.sent)
        .toList();
    final recent = history.length > historyWindow
        ? history.sublist(history.length - historyWindow)
        : history;

    final body = <String, dynamic>{
      'requestId': message.id,
      'locale': locale,
      'message': _clip(message.text),
      'context': {
        'summary': session.summary,
        'recentMessages': [
          for (final m in recent) {'role': m.role.name, 'text': _clip(m.text)},
        ],
        'preferences': session.preferences.toJson(),
        'tripDraft': session.tripDraft?.toJson(),
      },
    };

    try {
      final response = await _remote.sendMessage(body);
      final result = _parse(response, session);
      await _local.putMessage(message.copyWith(status: ChatMessageStatus.sent));
      await _local.putMessage(result.reply);
      await _local.saveSession(result.session);
      return result;
    } on Object catch (error) {
      await _local.putMessage(
        message.copyWith(status: ChatMessageStatus.failed),
      );
      if (error is AiChatApiException) rethrow;
      throw const AiChatApiException('bad_response');
    }
  }

  ({ChatMessage reply, ChatSession session}) _parse(
    Map<String, dynamic> json,
    ChatSession previous,
  ) {
    final draftJson = json['tripDraft'];
    final draft = draftJson is Map<String, dynamic>
        ? TripPlan.fromJson(draftJson)
        : null;
    final action = json['action'] as String? ?? 'answer';
    final changesTrip = action == 'trip_created' || action == 'trip_updated';
    final change = json['tripChange'];

    final session = ChatSession(
      id: previous.id,
      summary: json['summary'] as String? ?? previous.summary,
      preferences: TripPreferences.fromJson(
        (json['preferences'] as Map?)?.cast<String, dynamic>(),
      ),
      tripDraft: draft,
      missingFields:
          (json['missingFields'] as List?)?.cast<String>() ?? const [],
    );
    final reply = ChatMessage(
      id: _newId(),
      role: ChatRole.assistant,
      text: json['reply'] as String? ?? '',
      createdAt: _clock(),
      action: action,
      tripId: changesTrip ? draft?.id : null,
      tripVersion: changesTrip ? draft?.version : null,
      changedDays: change is Map
          ? (change['changedDays'] as List?)?.cast<int>() ?? const []
          : const [],
      sources: [
        for (final s in json['sources'] as List? ?? const [])
          SourceRef.fromJson(s as Map<String, dynamic>),
      ],
    );
    return (reply: reply, session: session);
  }

  static String _clip(String text) => text.length <= maxMessageChars
      ? text
      : text.substring(0, maxMessageChars);
}

/// Saved trips, kept on the device.
class TripRepository {
  TripRepository(this._local);

  final ChatLocalDataSource _local;

  List<TripPlan> loadAll() => _local.loadSavedTrips();
  Future<void> save(TripPlan trip) => _local.saveTrip(trip);
  Future<void> delete(String tripId) => _local.deleteTrip(tripId);
  bool isSaved(TripPlan trip) =>
      loadAll().any((t) => t.id == trip.id && t.version == trip.version);
}

final Random _random = Random.secure();

/// RFC 4122 version 4 UUID (the server validates `requestId` as a UUID).
String uuidV4() {
  final bytes = List<int>.generate(16, (_) => _random.nextInt(256));
  bytes[6] = (bytes[6] & 0x0f) | 0x40;
  bytes[8] = (bytes[8] & 0x3f) | 0x80;
  final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
      '${hex.substring(12, 16)}-${hex.substring(16, 20)}-${hex.substring(20)}';
}
