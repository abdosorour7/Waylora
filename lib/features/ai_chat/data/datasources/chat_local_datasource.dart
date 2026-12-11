import 'dart:convert';

import 'package:hive_flutter/hive_flutter.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/models/chat_session.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';

/// On-device storage for the conversation and saved trips.
///
/// Data belongs to one signed-in user: [openFor] wipes everything when a
/// different user (or the first user ever) opens it, so an account that signs
/// in on the same device never sees the previous account's chats or trips.
abstract class ChatLocalDataSource {
  Future<void> openFor(String uid);

  ChatSession? loadSession();
  Future<void> saveSession(ChatSession session);

  /// Oldest first.
  List<ChatMessage> loadMessages();
  Future<void> putMessage(ChatMessage message);

  /// Removes the current conversation (messages and session), not saved trips.
  Future<void> clearConversation();

  /// Most recently saved first.
  List<TripPlan> loadSavedTrips();
  Future<void> saveTrip(TripPlan trip);
  Future<void> deleteTrip(String tripId);

  /// Removes everything for the current user (used on sign-out).
  Future<void> clearAll();
}

class HiveChatLocalDataSource implements ChatLocalDataSource {
  static const String metaBoxName = 'ai_chat_meta';
  static const String messagesBoxName = 'ai_chat_messages';
  static const String tripsBoxName = 'ai_saved_trips';
  static const String _ownerKey = 'owner';
  static const String _sessionKey = 'session';

  /// Older messages are dropped; only a short window is sent to the server.
  static const int maxStoredMessages = 300;

  late Box<String> _meta;
  late Box<String> _messages;
  late Box<String> _trips;

  static Future<Box<String>> _open(String name) async => Hive.isBoxOpen(name)
      ? Hive.box<String>(name)
      : Hive.openBox<String>(name);

  Future<void> _ensureOpen() async {
    _meta = await _open(metaBoxName);
    _messages = await _open(messagesBoxName);
    _trips = await _open(tripsBoxName);
  }

  @override
  Future<void> openFor(String uid) async {
    await _ensureOpen();
    if (_meta.get(_ownerKey) != uid) {
      await clearAll();
      await _meta.put(_ownerKey, uid);
    }
  }

  @override
  ChatSession? loadSession() {
    final raw = _meta.get(_sessionKey);
    if (raw == null) return null;
    try {
      return ChatSession.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } on FormatException {
      return null;
    }
  }

  @override
  Future<void> saveSession(ChatSession session) =>
      _meta.put(_sessionKey, jsonEncode(session.toJson()));

  @override
  List<ChatMessage> loadMessages() {
    final messages = <ChatMessage>[];
    for (final raw in _messages.values) {
      try {
        messages.add(
          ChatMessage.fromJson(jsonDecode(raw) as Map<String, dynamic>),
        );
      } on Object {
        // Skip a corrupt entry rather than losing the whole conversation.
      }
    }
    return messages..sort((a, b) => a.createdAt.compareTo(b.createdAt));
  }

  @override
  Future<void> putMessage(ChatMessage message) async {
    await _messages.put(message.id, jsonEncode(message.toJson()));
    if (_messages.length > maxStoredMessages) {
      final oldest = loadMessages().take(_messages.length - maxStoredMessages);
      await _messages.deleteAll(oldest.map((m) => m.id));
    }
  }

  @override
  Future<void> clearConversation() async {
    await _messages.clear();
    await _meta.delete(_sessionKey);
  }

  @override
  List<TripPlan> loadSavedTrips() {
    final entries = <(DateTime, TripPlan)>[];
    for (final raw in _trips.values) {
      try {
        final json = jsonDecode(raw) as Map<String, dynamic>;
        entries.add((
          DateTime.parse(json['savedAt'] as String),
          TripPlan.fromJson(json['trip'] as Map<String, dynamic>),
        ));
      } on Object {
        // Skip a corrupt entry.
      }
    }
    entries.sort((a, b) => b.$1.compareTo(a.$1));
    return [for (final e in entries) e.$2];
  }

  @override
  Future<void> saveTrip(TripPlan trip) => _trips.put(
    trip.id,
    jsonEncode({
      'savedAt': DateTime.now().toIso8601String(),
      'trip': trip.toJson(),
    }),
  );

  @override
  Future<void> deleteTrip(String tripId) => _trips.delete(tripId);

  @override
  Future<void> clearAll() async {
    // Works before openFor too: sign-out can happen without opening the chat.
    await _ensureOpen();
    await _messages.clear();
    await _trips.clear();
    await _meta.clear();
  }
}
