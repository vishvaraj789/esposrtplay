import 'package:flutter/material.dart';

import '../../../core/widgets/app_top_bar.dart';
import '../content/legal_content.dart';

/// Scrollable reader for the Terms of Service and Privacy Policy.
class LegalScreen extends StatelessWidget {
  const LegalScreen({super.key, required this.title, required this.sections});

  const LegalScreen.terms({super.key})
      : title = 'Terms of Service',
        sections = kTermsSections;

  const LegalScreen.privacy({super.key})
      : title = 'Privacy Policy',
        sections = kPrivacySections;

  final String title;
  final List<LegalSection> sections;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppTopBar(title: title),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 40),
        children: [
          Text(
            'Last updated: $kLegalLastUpdated',
            style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: 16),
          for (final s in sections) ...[
            Text(s.heading, style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Text(s.body, style: theme.textTheme.bodyMedium?.copyWith(height: 1.5)),
            const SizedBox(height: 20),
          ],
        ],
      ),
    );
  }
}