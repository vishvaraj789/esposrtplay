import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../models/registration_admin_model.dart';

class RegistrationCard extends StatelessWidget {
  final AdminRegistration registration;
  final VoidCallback? onTap;

  const RegistrationCard({super.key, required this.registration, this.onTap});

  Color get _statusColor {
    switch (registration.status) {
      case RegistrationStatus.approved:
        return AppColors.green;
      case RegistrationStatus.rejected:
        return AppColors.danger;
      case RegistrationStatus.cancelled:
        return AppColors.textSecondary;
      case RegistrationStatus.pending:
        return AppColors.gold;
    }
  }

  Color get _paymentColor {
    switch (registration.paymentStatus) {
      case PaymentStatus.paid:
        return AppColors.green;
      case PaymentStatus.waived:
        return AppColors.textSecondary;
      case PaymentStatus.refunded:
        return AppColors.blue;
      case PaymentStatus.unpaid:
        return AppColors.gold;
    }
  }

  String get _fee {
    final fee = registration.entryFee;
    if (fee <= 0) return 'Free';
    return '₹${fee == fee.roundToDouble() ? fee.toStringAsFixed(0) : fee.toStringAsFixed(2)}';
  }

  String get _date {
    final d = registration.registeredAt;
    return d == null ? '-' : '${d.day}/${d.month}/${d.year}';
  }

  Widget _badge(String label, Color color, {double fontSize = 9.5}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(color: color, fontSize: fontSize, fontWeight: FontWeight.w800),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.hairline),
      ),
      child: Material(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        registration.teamName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _badge(registration.status.name, _statusColor),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  registration.tournamentName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _date,
                      style: const TextStyle(color: AppColors.textSecondary, fontSize: 11),
                    ),
                    Row(
                      children: [
                        Text(
                          _fee,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _badge(registration.paymentStatus.name, _paymentColor, fontSize: 9),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}