import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/registration_admin_model.dart';

Color registrationStatusColor(RegistrationStatus s) => switch (s) {
  RegistrationStatus.pending => AppColors.gold,
  RegistrationStatus.approved => AppColors.green,
  RegistrationStatus.rejected => AppColors.danger,
  RegistrationStatus.cancelled => AppColors.textSecondary,
};

Color paymentStatusColor(PaymentStatus p) => switch (p) {
  PaymentStatus.paid => AppColors.green,
  PaymentStatus.waived => AppColors.blue,
  PaymentStatus.unpaid => AppColors.gold,
  PaymentStatus.refunded => AppColors.purple,
};

String formatDate(DateTime? d) {
  if (d == null) return '-';
  final h = d.hour.toString().padLeft(2, '0');
  final m = d.minute.toString().padLeft(2, '0');
  return '${d.day}/${d.month}/${d.year} $h:$m';
}

String formatFee(double fee) {
  if (fee <= 0) return 'Free';
  final whole = fee == fee.roundToDouble();
  return '₹${whole ? fee.toStringAsFixed(0) : fee.toStringAsFixed(2)}';
}

class StatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  const StatusBadge({super.key, required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(color: color, fontSize: 9.5, fontWeight: FontWeight.w800),
      ),
    );
  }
}

class RegistrationListTile extends StatelessWidget {
  final AdminRegistration registration;
  final VoidCallback? onTap;

  const RegistrationListTile({super.key, required this.registration, this.onTap});

  @override
  Widget build(BuildContext context) {
    final r = registration;
    final logo = r.logoUrl;

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.hairline),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CircleAvatar(
                backgroundColor: AppColors.hairline,
                backgroundImage: logo != null && logo.isNotEmpty ? NetworkImage(logo) : null,
                child: logo == null || logo.isEmpty
                    ? const Icon(Icons.shield, color: Colors.white54, size: 18)
                    : null,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.teamName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      r.tournamentName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${formatDate(r.registeredAt)} · ${formatFee(r.entryFee)}',
                      style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  StatusBadge(label: r.status.name, color: registrationStatusColor(r.status)),
                  const SizedBox(height: 6),
                  StatusBadge(label: r.paymentStatus.name, color: paymentStatusColor(r.paymentStatus)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}