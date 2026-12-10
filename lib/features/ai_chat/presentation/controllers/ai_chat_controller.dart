import 'dart:async';

import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/datasources/ai_chat_remote_datasource.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/data/models/chat_session.dart';
import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';
import 'package:waylora/features/ai_chat/data/place_catalog.dart';
import 'package:waylora/features/ai_chat/data/repositories/chat_repository.dart';
import 'package:waylora/features/attractions/core/data/models/attraction_model.dart';

enum AiChatStatus { loading, signedOut, ready }

/// App-wide state for the trip assistant (registered as a permanent
/// dependency so it can wipe local chat data whenever the user signs out).
class AiChatController extends GetxController {
  AiChatController({
    required this._repository,
    required this._trips,
    required this._userChanges,
    required this._addToVisitList,
    required this._isInVisitList,
    required this._notify,
    PlaceCatalog? places,
  }) : places = places ?? PlaceCatalog();

  final ChatRepository _repository;
  final TripRepository _trips;
  final Stream<String?> _userChanges;
  final bool Function(AttractionModel) _addToVisitList;
  final bool Function(String) _isInVisitList;
  final void Function(String) _notify;
  final PlaceCatalog places;

  static const int maxMessageChars = ChatRepository.maxMessageChars;

  final Rx<AiChatStatus> status = AiChatStatus.loading.obs;
  final RxList<ChatMessage> messages = <ChatMessage>[].obs;
  final Rx<ChatSession> session = const ChatSession(id: '').obs;
  final RxList<TripPlan> savedTrips = <TripPlan>[].obs;
  final RxBool isSending = false.obs;
  final Rxn<AiChatApiException> lastError = Rxn<AiChatApiException>();

  StreamSubscription<String?>? _subscription;
  String? _uid;

  /// Storage work runs one step at a time so a quick sign-out/sign-in can't
  /// interleave a wipe with a load.
  Future<void> _queue = Future.value();

  @override
  void onInit() {
    super.onInit();
    // Map-database places arrive inside trips; keep them resolvable by id.
    ever<ChatSession>(
      session,
      (s) => places.remember(s.tripDraft?.places ?? const []),
    );
    ever<List<TripPlan>>(savedTrips, (trips) {
      for (final t in trips) {
        places.remember(t.places);
      }
    });
    _subscription = _userChanges.listen(
      (uid) => _queue = _queue.then((_) => _switchUser(uid)),
    );
  }

  @override
  void onClose() {
    _subscription?.cancel();
    super.onClose();
  }

  /// Completes when pending storage work has finished (used by tests).
  Future<void> get idle => _queue;

  Future<void> _switchUser(String? uid) async {
    final previous = _uid;
    _uid = uid;
    messages.clear();
    savedTrips.clear();
    lastError.value = null;
    if (uid == null) {
      status.value = AiChatStatus.signedOut;
      if (previous != null) await _repository.clearAll();
      return;
    }
    status.value = AiChatStatus.loading;
    await _repository.openFor(uid);
    session.value = _repository.loadSession();
    messages.assignAll(_repository.loadMessages());
    savedTrips.assignAll(_trips.loadAll());
    status.value = AiChatStatus.ready;
  }

  // ---------------------------------------------------------------------------
  // Conversation
  // ---------------------------------------------------------------------------

  TripPlan? get tripDraft => session.value.tripDraft;

  bool get canSend => status.value == AiChatStatus.ready && !isSending.value;

  /// Returns `false` when the text was not sent (empty, too long, or busy).
  Future<bool> send(String text) async {
    final trimmed = text.trim();
    if (trimmed.isEmpty || trimmed.length > maxMessageChars || !canSend) {
      return false;
    }
    final message = await _repository.addUserMessage(trimmed);
    messages.add(message);
    await _deliver(message);
    return true;
  }

  /// Sends a failed message again with the same id, so the server never
  /// answers (or charges) it twice.
  Future<void> retry(ChatMessage message) async {
    if (!canSend || message.status != ChatMessageStatus.failed) return;
    await _deliver(message);
  }

  Future<void> _deliver(ChatMessage message) async {
    isSending.value = true;
    lastError.value = null;
    _replace(message.copyWith(status: ChatMessageStatus.sending));
    try {
      final result = await _repository.send(
        message,
        session: session.value,
        locale: localeFor(message.text),
      );
      session.value = result.session;
    } on AiChatApiException catch (e) {
      lastError.value = e;
    } finally {
      messages.assignAll(_repository.loadMessages());
      isSending.value = false;
    }
  }

  void _replace(ChatMessage message) {
    final index = messages.indexWhere((m) => m.id == message.id);
    if (index >= 0) messages[index] = message;
  }

  Future<void> startNewConversation() async {
    if (isSending.value) return;
    session.value = await _repository.startNewConversation();
    messages.clear();
    lastError.value = null;
  }

  void dismissError() => lastError.value = null;

  /// The latest failed message, offered for retry in the error banner.
  ChatMessage? get lastFailedMessage {
    for (final m in messages.reversed) {
      if (m.status == ChatMessageStatus.failed) return m;
    }
    return null;
  }

  // ---------------------------------------------------------------------------
  // Trips
  // ---------------------------------------------------------------------------

  bool isTripSaved(TripPlan trip) =>
      savedTrips.any((t) => t.id == trip.id && t.version == trip.version);

  Future<void> saveTrip(TripPlan trip) async {
    await _trips.save(trip);
    savedTrips.assignAll(_trips.loadAll());
    _notify('Trip saved'.tr);
  }

  Future<void> deleteSavedTrip(String tripId) async {
    await _trips.delete(tripId);
    savedTrips.assignAll(_trips.loadAll());
  }

  bool isPlaceInVisitList(String placeId) =>
      _isInVisitList(places.attractionIdOf(placeId));

  /// Adds one place from a trip to the Visit List (an explicit user action).
  bool addPlaceToVisitList(String placeId) {
    final place = places.find(placeId);
    if (place == null || _isInVisitList(place.id)) return false;
    final added = _addToVisitList(place);
    if (added) _notify('Added to My List'.tr);
    return added;
  }

  /// Adds every trip place not already in the Visit List; returns how many.
  int addTripToVisitList(TripPlan trip) {
    var count = 0;
    for (final id in trip.placeIds) {
      final place = places.find(id);
      if (place != null &&
          !_isInVisitList(place.id) &&
          _addToVisitList(place)) {
        count++;
      }
    }
    _notify(
      count == 0
          ? 'All places are already in My List'.tr
          : 'Added $count ${count == 1 ? 'place' : 'places'} to My List',
    );
    return count;
  }
}

final RegExp _arabic = RegExp(r'[؀-ۿ]');

/// Replies follow the language the user writes in.
String localeFor(String text) => _arabic.hasMatch(text) ? 'ar' : 'en';

bool isArabicText(String text) => _arabic.hasMatch(text);

/// User-facing text for an API failure.
String errorMessageFor(AiChatApiException error) {
  final wait = error.retryAfter;
  String inTime() {
    if (wait == null || wait.inSeconds <= 0) return '';
    if (wait.inHours >= 1) return ' in about ${wait.inHours} h';
    if (wait.inMinutes >= 1) return ' in about ${wait.inMinutes} min';
    return ' in ${wait.inSeconds} s';
  }

  return switch (error.code) {
    'unauthenticated' ||
    'invalid_token' => 'Your session has expired. Please sign in again.',
    'quota_exceeded' =>
      "You've reached today's message limit. Try again${inTime()}.",
    'capacity_reached' =>
      'The assistant is resting after a busy day. Try again${inTime()}.',
    'model_rate_limited' || 'model_unavailable' =>
      'The assistant is busy right now. Try again${inTime().isEmpty ? ' in a moment' : inTime()}.',
    'model_invalid_output' =>
      "The assistant couldn't build a valid answer. Try again or rephrase.",
    'network' => 'No internet connection. Check your connection and try again.',
    'timeout' => 'The assistant took too long to answer. Try again.',
    'request_in_progress' => 'Still answering your previous message…',
    'not_configured' => 'The assistant is not set up in this build (AI_CHAT_BASE_URL is missing).',
    'invalid_request' || 'payload_too_large' =>
      'That message could not be sent. Try a shorter message.',
    _ => 'Something went wrong. Try again.',
  };
}
