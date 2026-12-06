import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'ai_ride_agent_controller.dart';

// =================================================================
// PUBLIC ENTRY POINT
// =================================================================

class AiRideAgentWidget extends StatelessWidget {
  final String? geminiApiKey;
  final void Function(Map<String, dynamic>)? onBookingJsonReady;

  const AiRideAgentWidget({
    super.key,
    this.geminiApiKey,
    this.onBookingJsonReady,
  });

  @override
  Widget build(BuildContext context) {
    final tag = 'ai_ride_agent_${identityHashCode(this)}';

    final controller = Get.put(
      AiRideAgentController(
        tag: tag,
        geminiApiKey: geminiApiKey,
        onBookingJsonReady: onBookingJsonReady,
      ),
      tag: tag,
    );

    // Re-register launcher every build so BuildContext stays fresh.
    Get.put<AiSheetLauncher>(
      _SheetLauncherImpl(context),
      tag: tag,
      permanent: false,
    );

    return _AiRideFab(c: controller);
  }
}

// =================================================================
// DRAGGABLE FLOATING BUTTON
// =================================================================

class _AiRideFab extends StatelessWidget {
  final AiRideAgentController c;
  const _AiRideFab({required this.c});

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    if (mq == null) return const SizedBox.shrink();

    const buttonSize = 62.0;
    // Reserve room for the pulse animation so it cannot paint off-screen.
    const visualMargin = 18.0;
    final screenSize = mq.size;
    final topInset = mq.padding.top;
    final bottomInset = mq.padding.bottom;
    final minX = visualMargin;
    final maxX = (screenSize.width - buttonSize - visualMargin).clamp(
      minX,
      double.infinity,
    );
    final minY = topInset + visualMargin;
    final maxY = (screenSize.height - bottomInset - buttonSize - visualMargin)
        .clamp(minY, double.infinity);

    return Obx(() {
      final pos = c.position.value;
      final x = pos.dx.clamp(minX, maxX).toDouble();
      final y = pos.dy.clamp(minY, maxY).toDouble();

      return Positioned(
        left: x,
        top: y,
        child: GestureDetector(
          onPanUpdate: (details) {
            c.position.value = Offset(
              (c.position.value.dx + details.delta.dx)
                  .clamp(minX, maxX)
                  .toDouble(),
              (c.position.value.dy + details.delta.dy)
                  .clamp(minY, maxY)
                  .toDouble(),
            );
          },
          onLongPress: c.openAgentSheet,
          onTap: () async {
            await c.toggleListening();
            if (!c.isInitialized.value &&
                c.lastSpeechError.value != null &&
                context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('Mic unavailable: ${c.lastSpeechError.value}'),
                  action: SnackBarAction(
                    label: 'Open',
                    onPressed: () => c.openAgentSheet(
                      initialMessage:
                      'Speech unavailable. Type your command instead.',
                    ),
                  ),
                ),
              );
            }
          },
          child: AnimatedScale(
            scale: c.isPulsing.value ? 1.12 : 1.0,
            duration: const Duration(milliseconds: 550),
            curve: Curves.easeInOut,
            child: Container(
              width: buttonSize,
              height: buttonSize,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: c.isListening.value
                      ? const [Color(0xFFEF4444), Color(0xFFF97316)]
                      : const [Color(0xFF16A34A), Color(0xFF22C55E)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF22C55E).withOpacity(0.4),
                    blurRadius: 14,
                    offset: const Offset(0, 6),
                  ),
                ],
                border: Border.all(color: Colors.white, width: 2),
              ),
              child: c.isProcessing.value
                  ? const Padding(
                padding: EdgeInsets.all(16),
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2.5,
                ),
              )
                  : Icon(
                c.isListening.value ? Icons.mic : Icons.auto_awesome,
                color: Colors.white,
                size: 28,
              ),
            ),
          ),
        ),
      );
    });
  }
}

// =================================================================
// SHEET LAUNCHER
// =================================================================

class _SheetLauncherImpl implements AiSheetLauncher {
  final BuildContext context;
  _SheetLauncherImpl(this.context);

  @override
  Future<void> launch(AiRideAgentController c, {String? initialMessage}) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      // Keep the conversation surface mounted while the user answers follow-up
      // questions. It is dismissed only by an explicit navigation action.
      isDismissible: false,
      enableDrag: false,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (sheetContext) => _AgentSheet(
        controller: c,
        initialMessage: initialMessage,
      ),
    );
  }
}

// =================================================================
// BOTTOM SHEET (StatefulWidget — owns its TextEditingController)
// =================================================================

class _AgentSheet extends StatefulWidget {
  final AiRideAgentController controller;
  final String? initialMessage;

  const _AgentSheet({
    required this.controller,
    this.initialMessage,
  });

  @override
  State<_AgentSheet> createState() => _AgentSheetState();
}

class _AgentSheetState extends State<_AgentSheet> {
  late final TextEditingController _textController;

  AiRideAgentController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: c.liveTranscript.value);
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 20,
      ),
      // FIX: Ensure Obx returns a Widget explicitly.
      child: Obx(() {
        return SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _header(context),
              if (widget.initialMessage != null)
                _errorBanner(widget.initialMessage!),
              const SizedBox(height: 12),
              if (c.conversation.isNotEmpty) _history(context),
              _inputField(),
              const SizedBox(height: 10),
              _actions(context),
              if (c.isProcessing.value) _processing(),
              if (c.conversation.isNotEmpty) _resetRow(),
              if (c.generatedJson.value != null) _jsonBlock(context),
            ],
          ),
        );
      }),
    );
  }

  // ---------------- SUB-WIDGETS ----------------

  Widget _header(BuildContext context) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFF22C55E)),
            SizedBox(width: 8),
            Text(
              'Chokro Voice AI Agent',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              height: 34,
              child: ToggleButtons(
                borderRadius: BorderRadius.circular(10),
                constraints: const BoxConstraints(minWidth: 46, minHeight: 32),
                isSelected: [isBn, !isBn],
                onPressed: (_) => c.toggleLocale(),
                children: const [
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('বাংলা', style: TextStyle(fontSize: 12)),
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('EN', style: TextStyle(fontSize: 12)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 4),
            IconButton(
              tooltip: isBn ? 'বন্ধ করুন' : 'Close',
              visualDensity: VisualDensity.compact,
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.close, size: 20),
            ),
          ],
        ),
      ],
    );
  }

  Widget _errorBanner(String msg) {
    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              msg,
              style: const TextStyle(color: Colors.orange, fontSize: 12),
            ),
          ),
          TextButton(
            onPressed: () async {
              await c.initSpeech();
            },
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }

  Widget _history(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        constraints: const BoxConstraints(maxHeight: 220),
        width: double.infinity,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: Theme.of(context).dividerColor),
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListView.builder(
          shrinkWrap: true,
          itemCount: c.conversation.length,
          itemBuilder: (_, i) {
            final m = c.conversation[i];
            final isUser = m.role == AiRole.user;
            return Align(
              alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 3),
                padding: const EdgeInsets.all(9),
                constraints: const BoxConstraints(maxWidth: 290),
                decoration: BoxDecoration(
                  color: isUser
                      ? const Color(0xFFDCFCE7)
                      : Theme.of(context)
                      .colorScheme
                      .surfaceContainerHighest,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  m.text,
                  style: TextStyle(color: isUser ? Colors.black87 : null),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _inputField() {
    // Keep the text field synchronized with partial speech-recognition results
    // while still allowing the user to edit or type an answer manually.
    return Obx(() {
      final transcript = c.liveTranscript.value;
      if (_textController.text != transcript) {
        _textController.value = TextEditingValue(
          text: transcript,
          selection: TextSelection.collapsed(offset: transcript.length),
        );
      }
      return TextField(
        controller: _textController,
        maxLines: 2,
        onChanged: (v) => c.liveTranscript.value = v,
        decoration: InputDecoration(
          labelText: c.isListening.value ? 'Listening...' : 'Voice / Command Text',
          hintText: 'e.g. মহাখালী থেকে গুলশান আজকে বিকাল চারটার সময় বাইক',
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          prefixIcon: Icon(
            c.isListening.value ? Icons.mic : Icons.edit,
            color: c.isListening.value ? Colors.red : null,
          ),
        ),
      );
    });
  }

  Widget _actions(BuildContext context) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Row(
      children: [
        Expanded(
          child: OutlinedButton.icon(
            onPressed: c.isProcessing.value
                ? null
                : () async {
              // Do not pop the sheet. Listening and every follow-up answer
              // happen inside this same live conversation modal.
              if (!c.isListening.value) {
                final typedText = _textController.text.trim();
                if (typedText.isNotEmpty) {
                  c.liveTranscript.value = typedText;
                }
              }
              await c.toggleListening();
            },
            icon: Icon(c.isListening.value ? Icons.stop : Icons.mic),
            label: Text(
              c.isListening.value
                  ? (isBn ? 'শোনা বন্ধ করুন' : 'Stop listening')
                  : (isBn ? 'ভয়েস চালু করুন' : 'Speak Now'),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ElevatedButton.icon(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF22C55E),
              foregroundColor: Colors.white,
            ),
            onPressed: c.isProcessing.value
                ? null
                : () async {
              final input = _textController.text.trim();
              if (input.isEmpty) return;
              c.liveTranscript.value = input;
              // Keep the modal open while the answer is parsed and the next
              // question/confirmation is spoken.
              await c.buildBookingJsonFromText(input);
            },
            icon: const Icon(Icons.code),
            label: Text(isBn ? 'উত্তর পাঠান' : 'Send Answer'),
          ),
        ),
      ],
    );
  }

  Widget _processing() => const Padding(
    padding: EdgeInsets.only(top: 14),
    child: Center(
      child: CircularProgressIndicator(color: Color(0xFF22C55E)),
    ),
  );

  Widget _resetRow() {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return TextButton.icon(
      onPressed: c.resetConversation,
      icon: const Icon(Icons.refresh),
      label: Text(isBn ? 'নতুন কথোপকথন' : 'Start new conversation'),
    );
  }

  Widget _jsonBlock(BuildContext context) {
    final pretty = c.prettyJson();
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Generated Booking JSON',
            style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
          ),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFF1A1F36),
              borderRadius: BorderRadius.circular(12),
            ),
            child: SelectableText(
              pretty,
              style: const TextStyle(
                color: Color(0xFF86EFAC),
                fontFamily: 'monospace',
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
