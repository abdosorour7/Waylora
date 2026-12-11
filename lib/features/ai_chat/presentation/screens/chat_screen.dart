import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/presentation/ai_chat_routes.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/chat_input_bar.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/message_bubble.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/preference_chips.dart';
import 'package:waylora/features/ai_chat/presentation/widgets/trip_card.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// The trip assistant conversation.
class ChatScreen extends GetView<AiChatController> {
  const ChatScreen({super.key, this.onSignIn});

  /// Opens the sign-in flow; shown to signed-out users and guests.
  final VoidCallback? onSignIn;

  static const List<String> suggestions = [
    'Plan a 2-day trip in Cairo',
    'عايز خطة يومين في القاهرة',
    '3 days in Luxor and Aswan',
    'How much is the Egyptian Museum ticket?',
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AttractionsColors.surface,
      appBar: AppBar(
        backgroundColor: AttractionsColors.surface,
        surfaceTintColor: Colors.transparent,
        title: Text('Trip assistant', style: AttractionsTextStyles.headlineMd),
        actions: [
          IconButton(
            tooltip: 'Saved trips',
            onPressed: AiChatRoutes.openSaved,
            icon: const Icon(Icons.bookmarks_outlined),
          ),
          Obx(
            () => IconButton(
              tooltip: 'New conversation',
              onPressed:
                  controller.status.value == AiChatStatus.ready &&
                      controller.messages.isNotEmpty &&
                      !controller.isSending.value
                  ? () => _confirmNewConversation(context)
                  : null,
              icon: const Icon(Icons.add_comment_outlined),
            ),
          ),
        ],
      ),
      body: Obx(() {
        switch (controller.status.value) {
          case AiChatStatus.loading:
            return const Center(
              child: CircularProgressIndicator(
                color: AttractionsColors.primary,
              ),
            );
          case AiChatStatus.signedOut:
            return _SignInPrompt(onSignIn: onSignIn);
          case AiChatStatus.ready:
            return Column(
              children: [
                Expanded(child: _MessageList(controller: controller)),
                _ErrorBanner(controller: controller),
                PreferenceChips(
                  preferences: controller.session.value.preferences,
                  missingFields: controller.session.value.missingFields,
                ),
                ChatInputBar(
                  enabled: !controller.isSending.value,
                  onSend: controller.send,
                ),
              ],
            );
        }
      }),
    );
  }

  Future<void> _confirmNewConversation(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Start a new conversation?'),
        content: const Text(
          'This clears the current messages and trip draft. Saved trips stay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Start new'),
          ),
        ],
      ),
    );
    if (confirmed == true) await controller.startNewConversation();
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({required this.controller});

  final AiChatController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final messages = controller.messages.toList();
      final sending = controller.isSending.value;
      if (messages.isEmpty) {
        return _EmptyState(onSuggestion: controller.send);
      }

      // Newest at the bottom: the list is reversed.
      final items = messages.reversed.toList();
      final draft = controller.tripDraft;
      return ListView.builder(
        reverse: true,
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        itemCount: items.length + (sending ? 1 : 0),
        itemBuilder: (context, index) {
          if (sending && index == 0) return const TypingIndicator();
          final message = items[index - (sending ? 1 : 0)];
          final showTrip =
              message.hasTrip && draft != null && draft.id == message.tripId;
          final outdated =
              showTrip && draft.version > (message.tripVersion ?? 0);
          return MessageBubble(
            key: ValueKey(message.id),
            message: message,
            onRetry: message.status == ChatMessageStatus.failed
                ? () => controller.retry(message)
                : null,
            attachment: showTrip
                ? TripCard(
                    trip: draft,
                    isOutdated: outdated,
                    changedDays: outdated ? const [] : message.changedDays,
                    onOpen: () => AiChatRoutes.openTrip(
                      draft,
                      isDraft: true,
                      changedDays: outdated ? const [] : message.changedDays,
                    ),
                  )
                : null,
          );
        },
      );
    });
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onSuggestion});

  final Future<bool> Function(String) onSuggestion;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 24),
        const Icon(
          Icons.auto_awesome_rounded,
          size: 48,
          color: AttractionsColors.primary,
        ),
        const SizedBox(height: 16),
        Text(
          'Plan your days anywhere in Egypt',
          textAlign: TextAlign.center,
          style: AttractionsTextStyles.headlineMd,
        ),
        const SizedBox(height: 8),
        Text(
          'Ask about places, or tell me your dates, group and budget and I will '
          'build a day-by-day plan. Write in Arabic or English.',
          textAlign: TextAlign.center,
          style: AttractionsTextStyles.bodyMd.copyWith(
            color: AttractionsColors.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 24),
        for (final s in ChatScreen.suggestions)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: OutlinedButton(
              onPressed: () => onSuggestion(s),
              style: OutlinedButton.styleFrom(
                foregroundColor: AttractionsColors.primary,
                side: const BorderSide(color: AttractionsColors.outlineVariant),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Text(
                s,
                textDirection: isArabicText(s)
                    ? TextDirection.rtl
                    : TextDirection.ltr,
              ),
            ),
          ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.controller});

  final AiChatController controller;

  @override
  Widget build(BuildContext context) {
    return Obx(() {
      final error = controller.lastError.value;
      if (error == null) return const SizedBox.shrink();
      final failed = controller.lastFailedMessage;
      return Container(
        key: const Key('chat-error'),
        margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
        padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
        decoration: BoxDecoration(
          color: AttractionsColors.errorContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: AttractionsColors.onErrorContainer,
              size: 18,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                errorMessageFor(error),
                style: AttractionsTextStyles.bodySm.copyWith(
                  color: AttractionsColors.onErrorContainer,
                ),
              ),
            ),
            if (error.isRetryable && failed != null)
              TextButton(
                onPressed: () => controller.retry(failed),
                child: const Text('Retry'),
              ),
            IconButton(
              tooltip: 'Dismiss',
              onPressed: controller.dismissError,
              icon: const Icon(Icons.close_rounded, size: 18),
            ),
          ],
        ),
      );
    });
  }
}

class _SignInPrompt extends StatelessWidget {
  const _SignInPrompt({this.onSignIn});

  final VoidCallback? onSignIn;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.lock_outline_rounded,
              size: 48,
              color: AttractionsColors.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              'Sign in to use the trip assistant',
              textAlign: TextAlign.center,
              style: AttractionsTextStyles.headlineMd,
            ),
            const SizedBox(height: 8),
            Text(
              'Your conversations and saved trips are kept on this device '
              'for your account.',
              textAlign: TextAlign.center,
              style: AttractionsTextStyles.bodyMd.copyWith(
                color: AttractionsColors.onSurfaceVariant,
              ),
            ),
            if (onSignIn != null) ...[
              const SizedBox(height: 20),
              FilledButton(onPressed: onSignIn, child: const Text('Sign in')),
            ],
          ],
        ),
      ),
    );
  }
}
