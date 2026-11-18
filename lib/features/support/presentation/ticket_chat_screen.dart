import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/app_dialog.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

/// One ticket as a conversation. [staff] is true when an admin opens it.
class TicketChatScreen extends ConsumerStatefulWidget {
  final String ticketId;
  final bool staff;
  const TicketChatScreen({super.key, required this.ticketId, this.staff = false});

  @override
  ConsumerState<TicketChatScreen> createState() => _TicketChatScreenState();
}

class _TicketChatScreenState extends ConsumerState<TicketChatScreen> {
  final _controller = TextEditingController();
  final _scroll = ScrollController();
  bool _sending = false;

  @override
  void dispose() {
    _controller.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _toBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.position.maxScrollExtent);
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _sending) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _sending = true);
    try {
      await ref.read(supportRepositoryProvider).reply(ticketId: widget.ticketId, text: text);
      _controller.clear();
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(cleanError(e))));
    }
    if (mounted) setState(() => _sending = false);
  }

  Future<void> _close() async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await AppDialog.confirm(
      context,
      title: 'Close this ticket?',
      message: 'No more messages can be added. You can open a new ticket any time.',
      confirmText: 'Close ticket',
    );
    if (ok != true) return;
    try {
      await ref.read(supportRepositoryProvider).closeTicket(widget.ticketId);
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(cleanError(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final ticket = ref.watch(ticketProvider(widget.ticketId)).value;
    final messages = ref.watch(ticketMessagesProvider(widget.ticketId)).value ?? const <SupportMessage>[];
    final closed = ticket?.status == TicketStatus.closed;

    ref.listen(ticketMessagesProvider(widget.ticketId), (_, __) => _toBottom());

    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar(
        ticket?.subject ?? 'Support ticket',
        actions: [
          if (ticket != null && !closed)
            IconButton(onPressed: _close, tooltip: 'Close ticket', icon: const Icon(Icons.check_circle_outline)),
        ],
      ),
      body: Column(
        children: [
          if (ticket != null)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
              child: Row(
                children: [
                  StatusPill(ticket.status.label, ticket.status.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      widget.staff ? 'From ${ticket.userName} · ${ticket.category.label}' : ticket.category.label,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),
          Expanded(
            child: messages.isEmpty
                ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
                : ListView.builder(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              itemCount: messages.length,
              itemBuilder: (context, i) {
                final m = messages[i];
                final mine = widget.staff ? m.isStaff : !m.isStaff;
                return _Bubble(message: m, mine: mine);
              },
            ),
          ),
          if (closed)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              color: AppColors.card,
              child: const SafeArea(
                top: false,
                child: Text('This ticket is closed.',
                    textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary)),
              ),
            )
          else
            Container(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
              decoration: const BoxDecoration(
                color: AppColors.card,
                border: Border(top: BorderSide(color: AppColors.hairline)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        style: const TextStyle(color: Colors.white),
                        minLines: 1,
                        maxLines: 5,
                        maxLength: 2000,
                        decoration: const InputDecoration(
                          hintText: 'Write a message',
                          hintStyle: TextStyle(color: AppColors.textSecondary),
                          counterText: '',
                          border: InputBorder.none,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: _sending ? null : _send,
                      icon: _sending
                          ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                          : const Icon(Icons.send_rounded, color: AppColors.purple),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Bubble extends StatelessWidget {
  final SupportMessage message;
  final bool mine;
  const _Bubble({required this.message, required this.mine});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: mine ? AppColors.purple.withValues(alpha: 0.28) : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: mine ? AppColors.purple.withValues(alpha: 0.6) : AppColors.hairline),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message.isStaff ? 'Support team' : message.senderName,
                style: TextStyle(
                  color: message.isStaff ? AppColors.green : AppColors.textSecondary,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                )),
            const SizedBox(height: 4),
            Text(message.text, style: const TextStyle(color: Colors.white, fontSize: 13.5, height: 1.4)),
            const SizedBox(height: 6),
            Text(supportDateTime(message.createdAt),
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 10.5)),
          ],
        ),
      ),
    );
  }
}
