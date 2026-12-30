import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/ai_chat/data/models/chat_message.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// One chat line. Arabic text is laid out right-to-left regardless of the
/// app's locale, so mixed Arabic/English conversations read naturally.
class MessageBubble extends StatelessWidget {
  const MessageBubble({
    super.key,
    required this.message,
    this.onRetry,
    this.attachment,
  });

  final ChatMessage message;
  final VoidCallback? onRetry;

  /// Shown under an assistant message (e.g. a trip card).
  final Widget? attachment;

  @override
  Widget build(BuildContext context) {
    final isUser = message.isUser;
    final failed = message.status == ChatMessageStatus.failed;
    final sending = message.status == ChatMessageStatus.sending;
    final rtl = isArabicText(message.text);

    final bubble = Container(
      constraints: BoxConstraints(
        maxWidth: MediaQuery.sizeOf(context).width * 0.8,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: isUser
            ? AttractionsColors.primary
            : AttractionsColors.surfaceContainerLowest,
        border: failed
            ? Border.all(color: AttractionsColors.error, width: 1.5)
            : isUser
            ? null
            : Border.all(color: AttractionsColors.outlineVariant),
        borderRadius: BorderRadius.only(
          topLeft: const Radius.circular(16),
          topRight: const Radius.circular(16),
          bottomLeft: Radius.circular(isUser ? 16 : 4),
          bottomRight: Radius.circular(isUser ? 4 : 16),
        ),
      ),
      child: Directionality(
        textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
        child: SelectableText(
          message.text,
          style: AttractionsTextStyles.bodyMd.copyWith(
            color: isUser
                ? AttractionsColors.onPrimary
                : AttractionsColors.onSurface,
            // Alexandria's Arabic letters need more room between lines.
            height: rtl ? 1.75 : 1.45,
          ),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: isUser
            ? CrossAxisAlignment.end
            : CrossAxisAlignment.start,
        children: [
          Opacity(opacity: sending ? 0.6 : 1, child: bubble),
          if (failed)
            TextButton.icon(
              key: const Key('retry-message'),
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded, size: 16),
              label: Text('ai_not_sent'.tr),
              style: TextButton.styleFrom(
                foregroundColor: AttractionsColors.error,
                textStyle: AttractionsTextStyles.labelSm,
                visualDensity: VisualDensity.compact,
              ),
            ),
          if (attachment != null) ...[const SizedBox(height: 8), attachment!],
        ],
      ),
    );
  }
}

/// Three pulsing dots while the assistant is answering.
class TypingIndicator extends StatefulWidget {
  const TypingIndicator({super.key});

  @override
  State<TypingIndicator> createState() => _TypingIndicatorState();
}

class _TypingIndicatorState extends State<TypingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'ai_typing'.tr,
      child: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: AttractionsColors.surfaceContainerLowest,
            border: Border.all(color: AttractionsColors.outlineVariant),
            borderRadius: BorderRadius.circular(16),
          ),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                final t = (_controller.value - i * 0.2) % 1.0;
                final opacity = 0.3 + 0.7 * (t < 0.5 ? t * 2 : (1 - t) * 2);
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Opacity(
                    opacity: opacity,
                    child: const CircleAvatar(
                      radius: 3.5,
                      backgroundColor: AttractionsColors.onSurfaceVariant,
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}
