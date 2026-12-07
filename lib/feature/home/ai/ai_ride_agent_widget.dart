/**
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
  final ScrollController _historyScroll = ScrollController();

  AiRideAgentController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: c.liveTranscript.value);
    // Auto-scroll the history as new messages arrive.
    ever(c.conversation, (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_historyScroll.hasClients) {
          _historyScroll.animateTo(
            _historyScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _historyScroll.dispose();
    super.dispose();
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Use a fixed fraction of the screen so the sheet cannot overflow.
    final media = MediaQuery.of(context);
    final sheetHeight = (media.size.height - media.viewInsets.bottom) * 0.88;

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: sheetHeight,
        child: Obx(() {
          return Column(
            children: [
              _handleBar(theme),
              _header(context, theme),
              const Divider(height: 1),
              Expanded(child: _body(context, theme)),
              _composer(context, theme),
            ],
          );
        }),
      ),
    );
  }

  // ==============================================================
  // SECTIONS
  // ==============================================================

  Widget _handleBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Container(
        width: 44,
        height: 5,
        decoration: BoxDecoration(
          color: theme.dividerColor,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
      child: Row(
        children: [
          // Title
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF16A34A), Color(0xFF22C55E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.auto_awesome,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Chokro Voice AI',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  c.isListening.value
                      ? (isBn ? 'শুনছি…' : 'Listening…')
                      : (isBn ? 'প্রস্তুত' : 'Ready'),
                  style: TextStyle(
                    fontSize: 11,
                    color: c.isListening.value
                        ? Colors.red
                        : theme.hintColor,
                  ),
                ),
              ],
            ),
          ),
          _languagePill(isBn),
          const SizedBox(width: 4),
          IconButton(
            tooltip: isBn ? 'বন্ধ করুন' : 'Close',
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _languagePill(bool isBn) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillSegment(label: 'বাংলা', active: isBn, onTap: () {
            if (!isBn) c.toggleLocale();
          }),
          _pillSegment(label: 'EN', active: !isBn, onTap: () {
            if (isBn) c.toggleLocale();
          }),
        ],
      ),
    );
  }

  Widget _pillSegment({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? Theme.of(context).colorScheme.surface
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: active
              ? [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 4,
              offset: const Offset(0, 1),
            )
          ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).hintColor,
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ThemeData theme) {
    return SingleChildScrollView(
      controller: _historyScroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.initialMessage != null) _errorBanner(widget.initialMessage!),
          if (c.conversation.isEmpty)
            _emptyState(theme)
          else
            ...c.conversation.map((m) => _bubble(m, theme)).toList(),
          if (c.isProcessing.value) _typingIndicator(theme),
          if (c.generatedJson.value != null) ...[
            const SizedBox(height: 12),
            _jsonExpansion(theme),
          ],
        ],
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.record_voice_over_outlined,
              size: 44, color: theme.hintColor),
          const SizedBox(height: 10),
          Text(
            isBn ? 'কথা বলে রাইড বুক করুন' : 'Book a ride by voice',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            isBn
                ? 'উদাহরণ: "মহাখালী থেকে গুলশান, আজকে বিকাল ৪টায় বাইক"'
                : 'Example: "From Mohakhali to Gulshan, today 4 PM by bike"',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: theme.hintColor),
          ),
        ],
      ),
    );
  }

  Widget _bubble(AiChatMessage m, ThemeData theme) {
    final isUser = m.role == AiRole.user;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment:
        isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 13,
              backgroundColor: const Color(0xFF22C55E),
              child: const Icon(Icons.auto_awesome,
                  size: 14, color: Colors.white),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFFDCFCE7)
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isUser ? 14 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 14),
                ),
              ),
              child: Text(
                m.text,
                style: const TextStyle(fontSize: 13.5, height: 1.35),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 6),
            CircleAvatar(
              radius: 13,
              backgroundColor: theme.colorScheme.primary,
              child: const Icon(Icons.person, size: 14, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  Widget _typingIndicator(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: const Color(0xFF22C55E),
            child:
            const Icon(Icons.auto_awesome, size: 14, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Container(
            padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text('Thinking…', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(String msg) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3CD),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded,
                size: 18, color: Color(0xFFB45309)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF7A5B00),
                  height: 1.35,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () async => c.initSpeech(),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _jsonExpansion(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding:
          const EdgeInsets.fromLTRB(12, 0, 12, 12),
          leading: const Icon(Icons.data_object, size: 18),
          title: const Text(
            'Generated booking JSON',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1F36),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                c.prettyJson(),
                style: const TextStyle(
                  color: Color(0xFF86EFAC),
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // COMPOSER
  // ==============================================================

  Widget _composer(BuildContext context, ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      padding: EdgeInsets.fromLTRB(
        12,
        10,
        12,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (c.conversation.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  foregroundColor: theme.hintColor,
                ),
                onPressed: c.resetConversation,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(
                  isBn ? 'নতুন কথোপকথন' : 'New conversation',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Obx(() {
                  // Keep the field synced with partial transcript but let
                  // the user edit freely.
                  final t = c.liveTranscript.value;
                  if (_textController.text != t) {
                    _textController.value = TextEditingValue(
                      text: t,
                      selection:
                      TextSelection.collapsed(offset: t.length),
                    );
                  }
                  return TextField(
                    controller: _textController,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _sendCurrentInput(),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: c.isListening.value
                          ? (isBn ? 'শুনছি…' : 'Listening…')
                          : (isBn ? 'আপনার উত্তর লিখুন…' : 'Type your answer…'),
                      prefixIcon: Icon(
                        c.isListening.value ? Icons.mic : Icons.edit,
                        size: 18,
                        color: c.isListening.value ? Colors.red : null,
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
              _circleButton(
                icon: c.isListening.value ? Icons.stop : Icons.mic,
                background: c.isListening.value
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF16A34A),
                tooltip: c.isListening.value ? 'Stop' : 'Speak',
                onTap: c.isProcessing.value
                    ? null
                    : () async {
                  if (!c.isListening.value) {
                    final t = _textController.text.trim();
                    if (t.isNotEmpty) c.liveTranscript.value = t;
                  }
                  await c.toggleListening();
                },
              ),
              const SizedBox(width: 8),
              _circleButton(
                icon: Icons.send,
                background: const Color(0xFF22C55E),
                tooltip: isBn ? 'উত্তর পাঠান' : 'Send',
                onTap: c.isProcessing.value ? null : _sendCurrentInput,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required Color background,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: onTap == null ? Colors.grey.shade400 : background,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }

  Future<void> _sendCurrentInput() async {
    final input = _textController.text.trim();
    if (input.isEmpty || c.isProcessing.value) return;
    c.liveTranscript.value = input;
    await c.buildBookingJsonFromText(input);
    if (mounted) _textController.clear();
  }
}


*/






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
  final ScrollController _historyScroll = ScrollController();

  AiRideAgentController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: c.liveTranscript.value);
    // Auto-scroll the history as new messages arrive.
    ever(c.conversation, (_) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_historyScroll.hasClients) {
          _historyScroll.animateTo(
            _historyScroll.position.maxScrollExtent,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
        }
      });
    });
  }

  @override
  void dispose() {
    _textController.dispose();
    _historyScroll.dispose();
    super.dispose();
  }

  // ==============================================================
  // BUILD
  // ==============================================================

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Use a fixed fraction of the screen so the sheet cannot overflow.
    final media = MediaQuery.of(context);
    final sheetHeight = (media.size.height - media.viewInsets.bottom) * 0.88;

    return Padding(
      padding: EdgeInsets.only(bottom: media.viewInsets.bottom),
      child: SizedBox(
        height: sheetHeight,
        child: Obx(() {
          return Column(
            children: [
              _handleBar(theme),
              _header(context, theme),
              const Divider(height: 1),
              Expanded(child: _body(context, theme)),
              _composer(context, theme),
            ],
          );
        }),
      ),
    );
  }

  // ==============================================================
  // SECTIONS
  // ==============================================================

  Widget _handleBar(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: Container(
        width: 44,
        height: 5,
        decoration: BoxDecoration(
          color: theme.dividerColor,
          borderRadius: BorderRadius.circular(3),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
      child: Row(
        children: [
          // Title avatar
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const LinearGradient(
                colors: [Color(0xFF16A34A), Color(0xFF22C55E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(Icons.auto_awesome,
                color: Colors.white, size: 20),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Chokro Voice AI',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
                Text(
                  c.isListening.value
                      ? (isBn ? 'শুনছি…' : 'Listening…')
                      : (isBn ? 'প্রস্তুত' : 'Ready'),
                  style: TextStyle(
                    fontSize: 11,
                    color: c.isListening.value
                        ? Colors.red
                        : theme.hintColor,
                  ),
                ),
              ],
            ),
          ),
          _languagePill(isBn),
          const SizedBox(width: 4),
          IconButton(
            tooltip: isBn ? 'বন্ধ করুন' : 'Close',
            visualDensity: VisualDensity.compact,
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, size: 20),
          ),
        ],
      ),
    );
  }

  Widget _languagePill(bool isBn) {
    return Container(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(20),
      ),
      padding: const EdgeInsets.all(2),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _pillSegment(
            label: 'বাংলা',
            active: isBn,
            onTap: () {
              if (!isBn) c.toggleLocale();
            },
          ),
          _pillSegment(
            label: 'EN',
            active: !isBn,
            onTap: () {
              if (isBn) c.toggleLocale();
            },
          ),
        ],
      ),
    );
  }

  Widget _pillSegment({
    required String label,
    required bool active,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: active
              ? Theme.of(context).colorScheme.surface
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          boxShadow: active
              ? [
            BoxShadow(
              color: Colors.black.withOpacity(0.08),
              blurRadius: 4,
              offset: const Offset(0, 1),
            )
          ]
              : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
            color: active
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).hintColor,
          ),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ThemeData theme) {
    return SingleChildScrollView(
      controller: _historyScroll,
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (widget.initialMessage != null)
            _errorBanner(widget.initialMessage!),
          if (c.conversation.isEmpty)
            _emptyState(theme)
          else
            ...c.conversation.map((m) => _bubble(m, theme)).toList(),
          if (c.isProcessing.value) _typingIndicator(theme),
          if (c.generatedJson.value != null) ...[
            const SizedBox(height: 12),
            _jsonExpansion(theme),
          ],
        ],
      ),
    );
  }

  Widget _emptyState(ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Icon(Icons.record_voice_over_outlined,
              size: 44, color: theme.hintColor),
          const SizedBox(height: 10),
          Text(
            isBn ? 'কথা বলে রাইড বুক করুন' : 'Book a ride by voice',
            style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
          ),
          const SizedBox(height: 6),
          Text(
            isBn
                ? 'উদাহরণ: "মহাখালী থেকে গুলশান, আজকে বিকাল ৪টায় বাইক"'
                : 'Example: "From Mohakhali to Gulshan, today 4 PM by bike"',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 12, color: theme.hintColor),
          ),
        ],
      ),
    );
  }

  Widget _bubble(AiChatMessage m, ThemeData theme) {
    final isUser = m.role == AiRole.user;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        mainAxisAlignment:
        isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (!isUser) ...[
            CircleAvatar(
              radius: 13,
              backgroundColor: const Color(0xFF22C55E),
              child: const Icon(Icons.auto_awesome,
                  size: 14, color: Colors.white),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              decoration: BoxDecoration(
                color: isUser
                    ? const Color(0xFFDCFCE7)
                    : theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(14),
                  topRight: const Radius.circular(14),
                  bottomLeft: Radius.circular(isUser ? 14 : 4),
                  bottomRight: Radius.circular(isUser ? 4 : 14),
                ),
              ),
              child: Text(
                m.text,
                style: const TextStyle(fontSize: 13.5, height: 1.35),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: 6),
            CircleAvatar(
              radius: 13,
              backgroundColor: theme.colorScheme.primary,
              child: const Icon(Icons.person, size: 14, color: Colors.white),
            ),
          ],
        ],
      ),
    );
  }

  Widget _typingIndicator(ThemeData theme) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          CircleAvatar(
            radius: 13,
            backgroundColor: const Color(0xFF22C55E),
            child:
            const Icon(Icons.auto_awesome, size: 14, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Container(
            padding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: const [
                SizedBox(
                  width: 12,
                  height: 12,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                SizedBox(width: 8),
                Text('Thinking…', style: TextStyle(fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _errorBanner(String msg) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3CD),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(Icons.warning_amber_rounded,
                size: 18, color: Color(0xFFB45309)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                msg,
                style: const TextStyle(
                  fontSize: 12,
                  color: Color(0xFF7A5B00),
                  height: 1.35,
                ),
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                visualDensity: VisualDensity.compact,
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              onPressed: () async => c.initSpeech(),
              child: const Text('Retry', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _jsonExpansion(ThemeData theme) {
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Theme(
        data: theme.copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 12),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          leading: const Icon(Icons.data_object, size: 18),
          title: const Text(
            'Generated booking JSON',
            style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
          ),
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF1A1F36),
                borderRadius: BorderRadius.circular(10),
              ),
              child: SelectableText(
                c.prettyJson(),
                style: const TextStyle(
                  color: Color(0xFF86EFAC),
                  fontFamily: 'monospace',
                  fontSize: 11.5,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==============================================================
  // COMPOSER
  // ==============================================================

  Widget _composer(BuildContext context, ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Container(
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        border: Border(top: BorderSide(color: theme.dividerColor)),
      ),
      padding: EdgeInsets.fromLTRB(
        12,
        10,
        12,
        12 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (c.conversation.isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  foregroundColor: theme.hintColor,
                ),
                onPressed: c.resetConversation,
                icon: const Icon(Icons.refresh, size: 16),
                label: Text(
                  isBn ? 'নতুন কথোপকথন' : 'New conversation',
                  style: const TextStyle(fontSize: 11.5),
                ),
              ),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Obx(() {
                  // Keep the field synced with the pending transcript.
                  // `liveTranscript` is cleared by the controller right
                  // after a message is submitted, so the field empties on
                  // send while the conversation history keeps the context.
                  final t = c.liveTranscript.value;
                  if (_textController.text != t) {
                    _textController.value = TextEditingValue(
                      text: t,
                      selection: TextSelection.collapsed(offset: t.length),
                    );
                  }
                  return TextField(
                    controller: _textController,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _sendCurrentInput(),
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: c.isListening.value
                          ? (isBn ? 'শুনছি…' : 'Listening…')
                          : (isBn
                          ? 'আপনার উত্তর লিখুন…'
                          : 'Type your answer…'),
                      prefixIcon: Icon(
                        c.isListening.value ? Icons.mic : Icons.edit,
                        size: 18,
                        color: c.isListening.value ? Colors.red : null,
                      ),
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24),
                        borderSide: BorderSide.none,
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                    ),
                  );
                }),
              ),
              const SizedBox(width: 8),
              _circleButton(
                icon: c.isListening.value ? Icons.stop : Icons.mic,
                background: c.isListening.value
                    ? const Color(0xFFEF4444)
                    : const Color(0xFF16A34A),
                tooltip: c.isListening.value ? 'Stop' : 'Speak',
                onTap: c.isProcessing.value
                    ? null
                    : () async {
                  if (!c.isListening.value) {
                    final t = _textController.text.trim();
                    if (t.isNotEmpty) c.liveTranscript.value = t;
                  }
                  await c.toggleListening();
                },
              ),
              const SizedBox(width: 8),
              _circleButton(
                icon: Icons.send,
                background: const Color(0xFF22C55E),
                tooltip: isBn ? 'উত্তর পাঠান' : 'Send',
                onTap: c.isProcessing.value ? null : _sendCurrentInput,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _circleButton({
    required IconData icon,
    required Color background,
    required String tooltip,
    required VoidCallback? onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: onTap == null ? Colors.grey.shade400 : background,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Icon(icon, color: Colors.white, size: 20),
          ),
        ),
      ),
    );
  }

  Future<void> _sendCurrentInput() async {
    final input = _textController.text.trim();
    if (input.isEmpty || c.isProcessing.value) return;
    // Hand the text to the controller; it clears `liveTranscript` itself
    // right after appending to `conversation`. The Obx sync will then
    // empty `_textController` on the next frame.
    await c.buildBookingJsonFromText(input);
  }
}