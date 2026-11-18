import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../widgets/support_widgets.dart';

/// New support ticket. [initialCategory] and [initialSubject] let other screens
/// open it pre-filled (for example a rejected registration).
class TicketCreateScreen extends ConsumerStatefulWidget {
  final TicketCategory initialCategory;
  final String initialSubject;
  const TicketCreateScreen({super.key, this.initialCategory = TicketCategory.account, this.initialSubject = ''});

  @override
  ConsumerState<TicketCreateScreen> createState() => _TicketCreateScreenState();
}

class _TicketCreateScreenState extends ConsumerState<TicketCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  late final _subject = TextEditingController(text: widget.initialSubject);
  final _message = TextEditingController();
  late TicketCategory _category = widget.initialCategory;
  bool _busy = false;

  @override
  void dispose() {
    _subject.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    setState(() => _busy = true);
    try {
      final id = await ref.read(supportRepositoryProvider).createTicket(
        category: _category,
        subject: _subject.text.trim(),
        message: _message.text.trim(),
      );
      if (!mounted) return;
      router.pushReplacement(Routes.supportTicketPath(id));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(cleanError(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar('Contact support'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text('What do you need help with?',
                style: TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in TicketCategory.values)
                  ChoiceChip(
                    avatar: Icon(c.icon, size: 16, color: c == _category ? Colors.white : AppColors.textSecondary),
                    label: Text(c.label),
                    selected: c == _category,
                    onSelected: (_) => setState(() => _category = c),
                    selectedColor: AppColors.purple,
                    backgroundColor: AppColors.chip,
                    labelStyle: TextStyle(color: c == _category ? Colors.white : AppColors.textSecondary),
                    side: BorderSide(color: c == _category ? AppColors.purple : AppColors.hairline),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _subject,
              style: const TextStyle(color: Colors.white),
              maxLength: 100,
              decoration: supportField('Subject', hint: 'A short summary'),
              validator: (v) => (v == null || v.trim().length < 3) ? 'Enter a short subject' : null,
            ),
            const SizedBox(height: 8),
            TextFormField(
              controller: _message,
              style: const TextStyle(color: Colors.white),
              minLines: 6,
              maxLines: 10,
              maxLength: 2000,
              decoration: supportField('Describe the problem',
                  hint: 'What happened? Include the tournament, team or amount if it applies.'),
              validator: (v) => (v == null || v.trim().length < 10) ? 'Please write at least 10 characters' : null,
            ),
            const SizedBox(height: 12),
            SupportButton(label: 'Send to support', busy: _busy, onPressed: _submit),
            const SizedBox(height: 10),
            const Text('Support replies in this app. You can follow the conversation under My support tickets.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
