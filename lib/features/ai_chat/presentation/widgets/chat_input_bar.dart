import 'package:get/get.dart';
import 'package:flutter/material.dart';
import 'package:waylora/features/ai_chat/presentation/controllers/ai_chat_controller.dart';
import 'package:waylora/features/attractions/core/theme/attractions_colors.dart';
import 'package:waylora/features/attractions/core/theme/attractions_text_styles.dart';

/// Text field + send button. Typing direction follows the text (Arabic → RTL).
class ChatInputBar extends StatefulWidget {
  const ChatInputBar({super.key, required this.enabled, required this.onSend});

  final bool enabled;

  /// Returns whether the text was accepted (the field is cleared if so).
  final Future<bool> Function(String text) onSend;

  @override
  State<ChatInputBar> createState() => _ChatInputBarState();
}

class _ChatInputBarState extends State<ChatInputBar> {
  final TextEditingController _text = TextEditingController();

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final value = _text.text;
    if (value.trim().isEmpty || !widget.enabled) return;
    _text.clear();
    final accepted = await widget.onSend(value);
    if (!accepted && mounted && _text.text.isEmpty) _text.text = value;
  }

  @override
  Widget build(BuildContext context) {
    final canSend = widget.enabled && _text.text.trim().isNotEmpty;
    final rtl = isArabicText(_text.text);
    final nearLimit =
        _text.text.length > AiChatController.maxMessageChars - 200;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
      decoration: const BoxDecoration(
        color: AttractionsColors.surfaceContainerLowest,
        border: Border(
          top: BorderSide(color: AttractionsColors.outlineVariant),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: TextField(
                key: const Key('chat-input'),
                controller: _text,
                minLines: 1,
                maxLines: 5,
                maxLength: AiChatController.maxMessageChars,
                textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _submit(),
                style: AttractionsTextStyles.bodyMd,
                decoration: InputDecoration(
                  hintText: 'ai_input_hint'.tr,
                  counterText: nearLimit
                      ? '${_text.text.length}/${AiChatController.maxMessageChars}'
                      : '',
                  filled: true,
                  fillColor: AttractionsColors.surfaceContainerLow,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            Padding(
              padding: EdgeInsets.only(bottom: nearLimit ? 22 : 2),
              child: IconButton.filled(
                key: const Key('chat-send'),
                tooltip: 'ai_send'.tr,
                onPressed: canSend ? _submit : null,
                icon: const Icon(Icons.send_rounded),
                style: IconButton.styleFrom(
                  backgroundColor: AttractionsColors.primary,
                  foregroundColor: AttractionsColors.onPrimary,
                  disabledBackgroundColor:
                  AttractionsColors.surfaceContainerHigh,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
