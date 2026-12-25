import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/constants/admin_config.dart';
import '../../admin/provider/admin_provider.dart';
import '../../auth/provider/auth_provider.dart';
import '../provider/chat_provider.dart';
import '../widgets/chat_bubble.dart';
import '../widgets/message_input.dart';

const _kBg = Color(0xFF0F172A);
const _kTextSecondary = Color(0xFF9CA0AF);

/// One chat room shared by every signed-in member.
class GlobalChatScreen extends ConsumerWidget {
  const GlobalChatScreen({super.key});

  Future<void> _send(BuildContext context, WidgetRef ref, String uid, bool isAdmin, String text) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(chatRepositoryProvider).sendGlobalMessage(senderId: uid, text: text, isAdmin: isAdmin);
    } catch (e) {
      debugPrint('[global chat] send failed: $e');
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't send your message")));
    }
  }

  Future<void> _confirmDelete(BuildContext context, WidgetRef ref, ChatMessage message) async {
    final messenger = ScaffoldMessenger.of(context);
    final repository = ref.read(chatRepositoryProvider);
    final yes = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete message?'),
        content: const Text('It will be removed for everyone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );
    if (yes != true) return;
    try {
      await repository.deleteGlobalMessage(message.id);
    } catch (e) {
      debugPrint('[global chat] delete failed: $e');
      messenger.showSnackBar(const SnackBar(content: Text("Couldn't delete the message")));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authStateProvider).value;
    final hasAdminClaim = ref.watch(isAdminProvider);

    if (user == null) {
      return const Scaffold(
        backgroundColor: _kBg,
        body: Center(child: Text('Please log in', style: TextStyle(color: _kTextSecondary))),
      );
    }

    final isAdmin = hasAdminClaim || user.email?.toLowerCase() == kAdminEmail.toLowerCase();
    final messagesAsync = ref.watch(globalMessagesProvider);

    return Scaffold(
      backgroundColor: _kBg,
      appBar: AppBar(
        title: const Text('Global Chat', style: TextStyle(color: Colors.white)),
        iconTheme: const IconThemeData(color: Colors.white),
        backgroundColor: _kBg,
        elevation: 0,
      ),
      body: Column(
        children: [
          Expanded(
            child: messagesAsync.when(
              loading: () => const Center(child: CircularProgressIndicator()),
              error: (e, _) => const Center(
                child: Text("Couldn't load the chat", style: TextStyle(color: Colors.white)),
              ),
              data: (messages) {
                if (messages.isEmpty) {
                  return const Center(
                    child: Text('No messages yet. Say hello 👋', style: TextStyle(color: _kTextSecondary)),
                  );
                }
                // Reversed list: it opens at the newest message and stays there.
                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.all(12),
                  itemCount: messages.length,
                  itemBuilder: (context, i) {
                    final m = messages[i];
                    final isMe = m.senderId == user.uid;
                    return GestureDetector(
                      onLongPress: isMe || isAdmin ? () => _confirmDelete(context, ref, m) : null,
                      child: ChatBubble(message: m, isMe: isMe, showSenderName: true),
                    );
                  },
                );
              },
            ),
          ),
          MessageInput(
            maxLength: 500,
            onSend: (text) => _send(context, ref, user.uid, isAdmin, text),
          ),
        ],
      ),
    );
  }
}
