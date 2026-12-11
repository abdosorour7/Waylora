import 'package:waylora/features/ai_chat/data/models/trip_plan.dart';

enum ChatRole { user, assistant }

/// `sending` and `failed` apply to user messages only.
enum ChatMessageStatus { sent, sending, failed }

/// One line in the conversation, stored on the device.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.role,
    required this.text,
    required this.createdAt,
    this.status = ChatMessageStatus.sent,
    this.action,
    this.tripId,
    this.tripVersion,
    this.changedDays = const [],
    this.sources = const [],
  });

  factory ChatMessage.fromJson(Map<String, dynamic> json) => ChatMessage(
    id: json['id'] as String,
    role: ChatRole.values.byName(json['role'] as String),
    text: json['text'] as String,
    createdAt: DateTime.parse(json['createdAt'] as String),
    status: ChatMessageStatus.values.byName(
      json['status'] as String? ?? 'sent',
    ),
    action: json['action'] as String?,
    tripId: json['tripId'] as String?,
    tripVersion: (json['tripVersion'] as num?)?.toInt(),
    changedDays: (json['changedDays'] as List?)?.cast<int>() ?? const [],
    sources: [
      for (final s in json['sources'] as List? ?? const [])
        SourceRef.fromJson(Map<String, dynamic>.from(s as Map)),
    ],
  );

  /// For user messages this is also the API `requestId`, so a retry of a
  /// failed message is recognised by the server and never charged twice.
  final String id;
  final ChatRole role;
  final String text;
  final DateTime createdAt;
  final ChatMessageStatus status;

  /// The API `action` that produced an assistant message.
  final String? action;

  /// Set when the reply created or changed the trip draft.
  final String? tripId;
  final int? tripVersion;
  final List<int> changedDays;
  final List<SourceRef> sources;

  bool get isUser => role == ChatRole.user;
  bool get hasTrip => tripId != null;

  ChatMessage copyWith({ChatMessageStatus? status}) => ChatMessage(
    id: id,
    role: role,
    text: text,
    createdAt: createdAt,
    status: status ?? this.status,
    action: action,
    tripId: tripId,
    tripVersion: tripVersion,
    changedDays: changedDays,
    sources: sources,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'role': role.name,
    'text': text,
    'createdAt': createdAt.toIso8601String(),
    'status': status.name,
    if (action != null) 'action': action,
    if (tripId != null) 'tripId': tripId,
    if (tripVersion != null) 'tripVersion': tripVersion,
    if (changedDays.isNotEmpty) 'changedDays': changedDays,
    if (sources.isNotEmpty) 'sources': [for (final s in sources) s.toJson()],
  };
}
