import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../../auth/provider/auth_provider.dart';
import '../models/support_models.dart';
import '../provider/support_provider.dart';
import '../repository/support_repository.dart' show kMaxAppealEvidence;
import '../widgets/support_widgets.dart';

/// File an appeal against a moderation decision. Each decision can be appealed once.
class AppealCreateScreen extends ConsumerStatefulWidget {
  final AppealType type;
  final String targetId;
  final String label;
  const AppealCreateScreen({super.key, required this.type, required this.targetId, required this.label});

  @override
  ConsumerState<AppealCreateScreen> createState() => _AppealCreateScreenState();
}

class _AppealCreateScreenState extends ConsumerState<AppealCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _reason = TextEditingController();
  final _picker = ImagePicker();
  final List<File> _evidence = [];
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_evidence.length >= kMaxAppealEvidence) return;
    try {
      final picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1600, imageQuality: 80);
      if (picked != null) setState(() => _evidence.add(File(picked.path)));
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Could not open your photos.')));
      }
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final uid = ref.read(authStateProvider).value?.uid;
    if (uid == null) return;
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(supportRepositoryProvider);

    setState(() => _busy = true);
    try {
      final urls = _evidence.isEmpty ? <String>[] : await repo.uploadEvidence(uid: uid, files: _evidence);
      final id = await repo.submitAppeal(
        type: widget.type,
        targetId: widget.targetId,
        reason: _reason.text.trim(),
        evidenceUrls: urls,
      );
      if (!mounted) return;
      router.pushReplacement(Routes.appealPath(id));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(cleanError(e))));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.backgroundDeep,
      appBar: supportAppBar('Appeal a decision'),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            SupportCard(
              child: Row(
                children: [
                  const Icon(Icons.gavel_outlined, color: AppColors.purple),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.type.label,
                            style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                        const SizedBox(height: 2),
                        Text(widget.label,
                            style: const TextStyle(color: Colors.white, fontSize: 14.5, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _reason,
              style: const TextStyle(color: Colors.white),
              minLines: 6,
              maxLines: 10,
              maxLength: 2000,
              decoration: supportField('Why should this be reviewed?', hint: widget.type.hint),
              validator: (v) => (v == null || v.trim().length < 20) ? 'Please explain in at least 20 characters' : null,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                const Text('Evidence', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
                const Spacer(),
                Text('${_evidence.length}/$kMaxAppealEvidence screenshots',
                    style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              ],
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (var i = 0; i < _evidence.length; i++)
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(_evidence[i], width: 86, height: 86, fit: BoxFit.cover),
                      ),
                      Positioned(
                        top: 2,
                        right: 2,
                        child: GestureDetector(
                          onTap: () => setState(() => _evidence.removeAt(i)),
                          child: const CircleAvatar(
                            radius: 11,
                            backgroundColor: Colors.black54,
                            child: Icon(Icons.close, size: 14, color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                if (_evidence.length < kMaxAppealEvidence)
                  GestureDetector(
                    onTap: _pick,
                    child: Container(
                      width: 86,
                      height: 86,
                      decoration: BoxDecoration(
                        color: AppColors.card,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.hairline),
                      ),
                      child: const Icon(Icons.add_photo_alternate_outlined, color: AppColors.textSecondary),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            SupportButton(label: 'Submit appeal', busy: _busy, onPressed: _submit),
            const SizedBox(height: 10),
            const Text('You can appeal each decision once, so include everything the reviewer needs.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}
