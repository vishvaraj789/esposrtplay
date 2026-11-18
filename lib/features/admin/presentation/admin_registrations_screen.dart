import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../routes/route_names.dart';
import '../models/registration_admin_model.dart';
import '../provider/registration_admin_provider.dart';
import '../widgets/registration_widgets.dart';

class AdminRegistrationsScreen extends ConsumerWidget {
  const AdminRegistrationsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listAsync = ref.watch(filteredRegistrationsProvider);
    final status = ref.watch(registrationStatusFilterProvider);
    final counts = ref.watch(registrationCountsProvider);
    final tournaments = ref.watch(tournamentLookupsProvider).value ?? const <TournamentLookup>[];
    final tournamentFilter = ref.watch(registrationTournamentFilterProvider);
    final paymentFilter = ref.watch(registrationPaymentFilterProvider);

    final tabs = <RegistrationStatus?>[null, ...RegistrationStatus.values];

    return Scaffold(
      backgroundColor: AppColors.backgroundDark,
      appBar: AppBar(
        backgroundColor: AppColors.backgroundDark,
        elevation: 0,
        title: const Text('Registrations'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: TextField(
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Search by team or tournament',
                hintStyle: TextStyle(color: AppColors.textSecondary),
                prefixIcon: Icon(Icons.search, color: AppColors.textSecondary),
                filled: true,
                fillColor: AppColors.card,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
              ),
              onChanged: (v) => ref.read(registrationSearchProvider.notifier).setQuery(v),
            ),
          ),
          SizedBox(
            height: 40,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              children: tabs.map((s) {
                final selected = status == s;
                final label = s == null ? 'All' : labelFor(s);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    label: Text('$label (${counts[s] ?? 0})'),
                    selected: selected,
                    onSelected: (_) => ref.read(registrationStatusFilterProvider.notifier).setFilter(s),
                    selectedColor: AppColors.primary,
                    backgroundColor: AppColors.card,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppColors.textSecondary,
                      fontSize: 12.5,
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: _FilterDropdown<String?>(
                    value: tournamentFilter,
                    hint: 'All tournaments',
                    items: [
                      const DropdownMenuItem(value: null, child: Text('All tournaments')),
                      ...tournaments.map((t) => DropdownMenuItem(
                        value: t.id,
                        child: Text(t.name, overflow: TextOverflow.ellipsis),
                      )),
                    ],
                    onChanged: (v) => ref.read(registrationTournamentFilterProvider.notifier).setFilter(v),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _FilterDropdown<PaymentStatus?>(
                    value: paymentFilter,
                    hint: 'Any payment',
                    items: [
                      const DropdownMenuItem(value: null, child: Text('Any payment')),
                      ...PaymentStatus.values.map((p) => DropdownMenuItem(value: p, child: Text(labelFor(p)))),
                    ],
                    onChanged: (v) => ref.read(registrationPaymentFilterProvider.notifier).setFilter(v),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: listAsync.when(
              loading: () => const Center(child: CircularProgressIndicator(color: AppColors.secondary)),
              error: (e, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(
                    'Could not load registrations: $e',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              ),
              data: (list) {
                if (list.isEmpty) {
                  return Center(
                    child: Text('No registrations found', style: TextStyle(color: AppColors.textSecondary)),
                  );
                }
                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  itemCount: list.length,
                  itemBuilder: (context, i) {
                    final r = list[i];
                    return RegistrationListTile(
                      registration: r,
                      onTap: () => context.push(Routes.adminRegistrationDetailsPath(r.tournamentId, r.teamId)),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FilterDropdown<T> extends StatelessWidget {
  final T value;
  final String hint;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?> onChanged;

  const _FilterDropdown({
    required this.value,
    required this.hint,
    required this.items,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.hairline),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<T>(
          value: value,
          isExpanded: true,
          dropdownColor: AppColors.card,
          iconEnabledColor: AppColors.textSecondary,
          style: const TextStyle(color: Colors.white, fontSize: 13),
          hint: Text(hint, style: TextStyle(color: AppColors.textSecondary, fontSize: 13)),
          items: items,
          onChanged: onChanged,
        ),
      ),
    );
  }
}