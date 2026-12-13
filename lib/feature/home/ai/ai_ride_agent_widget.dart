import 'dart:async';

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
          onTap: () => c.openAgentSheet(),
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
// BOTTOM SHEET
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
  Worker? _transcriptWorker;
  Worker? _convWorker;

  AiRideAgentController get c => widget.controller;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController(text: c.liveTranscript.value);
    _transcriptWorker = ever<String>(c.liveTranscript, (val) {
      if (!mounted) return;
      if (_textController.text != val) {
        _textController.text = val;
        _textController.selection = TextSelection.collapsed(
          offset: _textController.text.length,
        );
      }
    });
    _convWorker = ever(c.conversation, (List<AiChatMessage> list) {
      if (mounted && list.isNotEmpty && list.last.role == AiRole.user) {
        _textController.clear();
        if (c.liveTranscript.value.isNotEmpty) {
          c.liveTranscript.value = '';
        }
      }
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
    _transcriptWorker?.dispose();
    _convWorker?.dispose();
    _textController.dispose();
    _historyScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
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
    final speaking = c.isSpeaking.value;
    final listening = c.isListening.value;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 4, 8, 12),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [Color(0xFF16A34A), Color(0xFF22C55E)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: const Icon(
              Icons.auto_awesome,
              color: Colors.white,
              size: 20,
            ),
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
                  listening
                      ? (isBn ? 'শুনছি…' : 'Listening…')
                      : speaking
                      ? (isBn ? 'বলছি…' : 'Speaking…')
                      : (isBn ? 'প্রস্তুত' : 'Ready'),
                  style: TextStyle(
                    fontSize: 11,
                    color: listening
                        ? Colors.red
                        : speaking
                        ? const Color(0xFF16A34A)
                        : theme.hintColor,
                  ),
                ),
              ],
            ),
          ),
          if (speaking)
            IconButton(
              tooltip: isBn ? 'ভয়েস বন্ধ করুন' : 'Stop speaking',
              visualDensity: VisualDensity.compact,
              onPressed: () => unawaited(c.stopSpeaking()),
              icon: const Icon(Icons.volume_off, size: 20),
            ),
          _languagePill(isBn),
          const SizedBox(width: 4),
          IconButton(
            tooltip: isBn ? 'বন্ধ করুন' : 'Close',
            visualDensity: VisualDensity.compact,
            onPressed: () {
              unawaited(c.stopSpeaking());
              Navigator.of(context).pop();
            },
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
          if (c.pendingScheduledBooking.value != null) ...[
            _scheduledCountdownCard(theme),
            const SizedBox(height: 12),
          ],
          if (c.savedTrips.isNotEmpty) ...[
            _savedTripsBar(theme),
            const SizedBox(height: 12),
          ],
          if (c.conversation.isEmpty)
            _emptyState(theme)
          else
            ...c.conversation.map((m) => _bubble(m, theme)),
          if (c.isProcessing.value) _typingIndicator(theme),
          if (c.generatedJson.value != null) ...[
            const SizedBox(height: 12),
            _jsonExpansion(theme),
          ],
        ],
      ),
    );
  }

  Widget _scheduledCountdownCard(ThemeData theme) {
    final pending = c.pendingScheduledBooking.value;
    if (pending == null) return const SizedBox.shrink();

    final isBn = c.selectedLocale.value == 'bn_BD';
    final secs = c.scheduledRemainingSeconds.value;
    final days = secs ~/ 86400;
    final hours = (secs % 86400) ~/ 3600;
    final mins = ((secs % 3600) ~/ 60).toString().padLeft(2, '0');
    final remSecs = (secs % 60).toString().padLeft(2, '0');
    final timeFormatted = days > 0
        ? '${days}d ${hours.toString().padLeft(2, '0')}:$mins:$remSecs'
        : hours > 0
            ? '${hours.toString().padLeft(2, '0')}:$mins:$remSecs'
            : '$mins:$remSecs';
    final pickup = pending['pickup_location']?.toString() ?? '';
    final dropoff = pending['dropoff_location']?.toString() ?? '';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFFDE68A)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.timer_outlined,
                  color: Color(0xFFB45309), size: 20),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isBn
                      ? 'অপেক্ষমাণ পোস্ট: $timeFormatted বাকি'
                      : 'Posting in $timeFormatted',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
            ],
          ),
          if (pickup.isNotEmpty && dropoff.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              '$pickup → $dropoff',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: Color(0xFF78350F),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF22C55E),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () => c.postScheduledNow(),
                  icon: const Icon(Icons.bolt, size: 16),
                  label: Text(isBn ? 'এখনই পোস্ট করুন' : 'Post Instantly'),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: () => c.cancelScheduledBooking(),
                child: Text(isBn ? 'বাতিল' : 'Cancel'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _savedTripsBar(ThemeData theme) {
    final isBn = c.selectedLocale.value == 'bn_BD';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              isBn ? 'সেভ করা ট্রিপ (১-ট্যাপে বুক)' : 'SAVED TRIPS (FUTURE CALL)',
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: theme.hintColor,
                letterSpacing: 0.5,
              ),
            ),
            GestureDetector(
              onTap: c.clearAllSavedTrips,
              child: Text(
                isBn ? 'সব মুছুন' : 'Clear all',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: Colors.red,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        SizedBox(
          height: 36,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: c.savedTrips.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final trip = c.savedTrips[index];
              final rideType = trip['ride_type']?.toString() ?? 'ride_share';
              final pickup = trip['pickup_location']?.toString() ?? '';
              final dropoff = trip['dropoff_location']?.toString() ?? '';
              final icon = rideType == 'carpooling'
                  ? Icons.eco
                  : rideType == 'intercity'
                      ? Icons.landscape
                      : Icons.bolt;
              final tag = rideType == 'carpooling'
                  ? 'Carpool'
                  : rideType == 'intercity'
                      ? 'Intercity'
                      : 'Ride';

              return InputChip(
                avatar: Icon(icon, size: 15, color: const Color(0xFF16A34A)),
                label: Text(
                  '$tag: $pickup → $dropoff',
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                backgroundColor: const Color(0xFFE8F8F0),
                side: BorderSide(
                  color: const Color(0xFF22C55E).withValues(alpha: 0.35),
                ),
                onPressed: () => c.recallSavedTrip(trip),
                onDeleted: () => c.deleteSavedTrip(index),
                deleteIconColor: Colors.grey.shade600,
              );
            },
          ),
        ),
      ],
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
            const CircleAvatar(
              radius: 13,
              backgroundColor: Color(0xFF22C55E),
              child: Icon(Icons.auto_awesome, size: 14, color: Colors.white),
            ),
            const SizedBox(width: 6),
          ],
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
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
          if (!isUser) ...[
            const SizedBox(width: 4),
            IconButton(
              tooltip: c.selectedLocale.value == 'bn_BD' ? 'শুনুন' : 'Listen',
              visualDensity: VisualDensity.compact,
              iconSize: 18,
              onPressed: () => unawaited(c.speak(m.text)),
              icon: const Icon(Icons.volume_up_outlined),
            ),
          ],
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
          const CircleAvatar(
            radius: 13,
            backgroundColor: Color(0xFF22C55E),
            child: Icon(Icons.auto_awesome, size: 14, color: Colors.white),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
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
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _textController,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onChanged: (v) {
                      if (c.liveTranscript.value != v) {
                        c.liveTranscript.value = v;
                      }
                    },
                    decoration: InputDecoration(
                      hintText: isBn
                          ? 'কমান্ড লিখুন বা মাইকে বলুন…'
                          : 'Type a command or speak…',
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(22),
                      ),
                      suffixIcon: IconButton(
                        tooltip: isBn ? 'পাঠান' : 'Send',
                        icon: const Icon(Icons.send_rounded, size: 20),
                        onPressed: () async {
                          final t = _textController.text.trim();
                          if (t.isEmpty) return;
                          _textController.clear();
                          await c.cancelListeningWithoutSend();
                          await c.buildBookingJsonFromText(t);
                        },
                      ),
                    ),
                    onSubmitted: (v) async {
                      final t = v.trim();
                      if (t.isEmpty) return;
                      _textController.clear();
                      await c.cancelListeningWithoutSend();
                      await c.buildBookingJsonFromText(t);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Obx(() {
                  final listening = c.isListening.value;
                  return IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: listening
                          ? const Color(0xFFEF4444)
                          : const Color(0xFF16A34A),
                    ),
                    onPressed: c.toggleListening,
                    icon: Icon(
                      listening ? Icons.stop : Icons.mic,
                      color: Colors.white,
                    ),
                  );
                }),
                const SizedBox(width: 4),
                IconButton(
                  tooltip: isBn ? 'রিসেট' : 'Reset',
                  onPressed: () {
                    c.resetConversation();
                    _textController.clear();
                  },
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}