import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/report_model.dart';
import '../provider/report_provider.dart';
import '../repository/report_repository.dart' show kMaxEvidenceImages, kMaxEvidenceBytes;
import '../widgets/report_widgets.dart';

/// Everything a screen can pre-fill when it sends the player here
/// (e.g. "Dispute result" on a match, "Report player" on a profile).
class ReportPrefill {
  final ReportType? type;
  final String? reportedUid;
  final String? reportedName;
  final String? reportedTeamId;
  final String? reportedTeamName;
  final String? matchId;
  final String? matchLabel;

  const ReportPrefill({
    this.type,
    this.reportedUid,
    this.reportedName,
    this.reportedTeamId,
    this.reportedTeamName,
    this.matchId,
    this.matchLabel,
  });
}

class ReportCreateScreen extends ConsumerStatefulWidget {
  final ReportPrefill prefill;
  const ReportCreateScreen({super.key, this.prefill = const ReportPrefill()});

  @override
  ConsumerState<ReportCreateScreen> createState() => _ReportCreateScreenState();
}

class _ReportCreateScreenState extends ConsumerState<ReportCreateScreen> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _subject = TextEditingController();
  final _match = TextEditingController();
  final _description = TextEditingController();
  final _picker = ImagePicker();

  late ReportType _type = widget.prefill.type ?? ReportType.player;
  final List<File> _evidence = [];

  @override
  void initState() {
    super.initState();
    final p = widget.prefill;
    _subject.text = (_isTeamType ? p.reportedTeamName : p.reportedName) ?? p.reportedName ?? p.reportedTeamName ?? '';
    _match.text = p.matchLabel ?? '';
  }

  @override
  void dispose() {
    _title.dispose();
    _subject.dispose();
    _match.dispose();
    _description.dispose();
    super.dispose();
  }

  bool get _isTeamType => _type == ReportType.team;
  bool get _isDispute => _type == ReportType.matchDispute;

  String get _subjectLabel => _isTeamType ? 'Team name' : 'Player nickname or Free Fire UID';

  Future<void> _pickImage() async {
    if (_evidence.length >= kMaxEvidenceImages) return;
    try {
      // Screenshots are stored in Firestore, so keep them small.
      final picked = await _picker.pickImage(source: ImageSource.gallery, maxWidth: 1000, imageQuality: 60);
      if (picked == null || !mounted) return;
      final size = await picked.length();
      if (size > kMaxEvidenceBytes) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('That image is ${(size / 1024).round()} KB. Choose one under ${kMaxEvidenceBytes ~/ 1024} KB.')),
        );
        return;
      }
      setState(() => _evidence.add(File(picked.path)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not pick image: $e')));
    }
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();

    final p = widget.prefill;
    final subject = _subject.text.trim();

    // Only keep the prefilled ids if the player didn't change the name.
    final keepPlayerId = !_isTeamType && !_isDispute && subject == (p.reportedName ?? '');
    final keepTeamId = _isTeamType && subject == (p.reportedTeamName ?? '');

    final id = await ref.read(reportSubmitControllerProvider.notifier).submit(
      type: _type,
      title: _title.text,
      description: _description.text,
      reportedUid: keepPlayerId ? p.reportedUid : null,
      reportedName: (!_isTeamType && !_isDispute && subject.isNotEmpty) ? subject : null,
      reportedTeamId: keepTeamId ? p.reportedTeamId : null,
      reportedTeamName: (_isTeamType && subject.isNotEmpty) ? subject : null,
      matchId: p.matchId,
      matchLabel: _match.text,
      evidence: _evidence,
    );

    if (!mounted) return;
    if (id == null) {
      final err = ref.read(reportSubmitControllerProvider).error;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not submit report: $err')));
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Report submitted. Our moderators will review it.')),
    );
    context.pushReplacement(Routes.reportDetailsPath(id));
  }

  InputDecoration _decoration(String label, {String? hint}) => InputDecoration(
    labelText: label,
    hintText: hint,
    labelStyle: const TextStyle(color: AppColors.textSecondary),
    hintStyle: TextStyle(color: AppColors.textSecondary.withValues(alpha: 0.6)),
    filled: true,
    fillColor: AppColors.card,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.danger),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.danger, width: 1.5),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final submitting = ref.watch(reportSubmitControllerProvider).isLoading;
    final matchLocked = widget.prefill.matchId != null;

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(backgroundColor: AppColors.backgroundDark, elevation: 0, title: const Text('New Report')),
      body: AbsorbPointer(
        absorbing: submitting,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text('What are you reporting?',
                  style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 10),
              GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.4,
                children: [
                  for (final t in ReportType.values)
                    _TypeTile(
                      type: t,
                      selected: _type == t,
                      onTap: () => setState(() => _type = t),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(_type.hint, style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
              const SizedBox(height: 18),
              TextFormField(
                controller: _title,
                style: const TextStyle(color: Colors.white),
                textCapitalization: TextCapitalization.sentences,
                maxLength: 80,
                decoration: _decoration('Title', hint: 'Short summary of the problem'),
                validator: (v) => (v == null || v.trim().length < 5) ? 'Enter a short title (5+ characters)' : null,
              ),
              const SizedBox(height: 6),
              if (!_isDispute) ...[
                TextFormField(
                  controller: _subject,
                  style: const TextStyle(color: Colors.white),
                  decoration: _decoration(_subjectLabel),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'Who are you reporting?' : null,
                ),
                const SizedBox(height: 14),
              ],
              TextFormField(
                controller: _match,
                enabled: !matchLocked,
                style: const TextStyle(color: Colors.white),
                decoration: _decoration(
                  _isDispute ? 'Match' : 'Match (optional)',
                  hint: 'e.g. Round 2 - Team A vs Team B',
                ),
                validator: (v) => (_isDispute && (v == null || v.trim().isEmpty)) ? 'Which match is this about?' : null,
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _description,
                style: const TextStyle(color: Colors.white),
                textCapitalization: TextCapitalization.sentences,
                minLines: 5,
                maxLines: 10,
                maxLength: 1500,
                decoration: _decoration(
                  'What happened?',
                  hint: _isDispute
                      ? 'Explain what is wrong with the result and what you think it should be.'
                      : 'Describe what you saw: when, where and how.',
                ),
                validator: (v) => (v == null || v.trim().length < 20) ? 'Please give a bit more detail (20+ characters)' : null,
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  const Text('Evidence',
                      style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800)),
                  const SizedBox(width: 8),
                  Text('${_evidence.length}/$kMaxEvidenceImages screenshots',
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 92,
                child: ListView(
                  scrollDirection: Axis.horizontal,
                  children: [
                    for (var i = 0; i < _evidence.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(right: 10),
                        child: Stack(
                          children: [
                            ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: Image.file(_evidence[i], width: 92, height: 92, fit: BoxFit.cover),
                            ),
                            Positioned(
                              top: 4,
                              right: 4,
                              child: GestureDetector(
                                onTap: () => setState(() => _evidence.removeAt(i)),
                                child: Container(
                                  padding: const EdgeInsets.all(3),
                                  decoration: const BoxDecoration(color: Colors.black87, shape: BoxShape.circle),
                                  child: const Icon(Icons.close, size: 14, color: Colors.white),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_evidence.length < kMaxEvidenceImages)
                      GestureDetector(
                        onTap: _pickImage,
                        child: Container(
                          width: 92,
                          height: 92,
                          decoration: BoxDecoration(
                            color: AppColors.card,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.hairline),
                          ),
                          child: const Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_outlined, color: AppColors.secondary),
                              SizedBox(height: 4),
                              Text('Add', style: TextStyle(color: AppColors.textSecondary, fontSize: 12)),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Screenshots of the lobby, scoreboard or the player in question help moderators act faster.',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
              const SizedBox(height: 24),
              SizedBox(
                height: 50,
                child: FilledButton(
                  onPressed: submitting ? null : _submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: submitting
                      ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                  )
                      : const Text('Submit report', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'False or abusive reports can lead to action against your own account.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 11.5),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }
}

class _TypeTile extends StatelessWidget {
  final ReportType type;
  final bool selected;
  final VoidCallback onTap;
  const _TypeTile({required this.type, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final color = reportTypeColor(type);
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: selected ? color.withValues(alpha: 0.14) : AppColors.card,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: selected ? color : AppColors.hairline, width: selected ? 1.5 : 1),
        ),
        child: Row(
          children: [
            Icon(reportTypeIcon(type), color: color, size: 20),
            const SizedBox(width: 8),
            Expanded(
              child: Text(type.label,
                  maxLines: 2,
                  style: TextStyle(
                    color: selected ? Colors.white : AppColors.textSecondary,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  )),
            ),
          ],
        ),
      ),
    );
  }
}