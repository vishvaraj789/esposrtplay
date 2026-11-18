import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String supportDateTime(DateTime date) {
  final d = date.toLocal();
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  final minute = d.minute.toString().padLeft(2, '0');
  return '${d.day} ${_months[d.month - 1]}, $hour:$minute ${d.hour >= 12 ? 'PM' : 'AM'}';
}

String cleanError(Object? e) => (e?.toString() ?? 'Something went wrong').replaceFirst('Exception: ', '');

AppBar supportAppBar(String title, {List<Widget>? actions}) => AppBar(
  backgroundColor: AppColors.backgroundDeep,
  foregroundColor: Colors.white,
  elevation: 0,
  title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
  actions: actions,
);

class StatusPill extends StatelessWidget {
  final String text;
  final Color color;
  const StatusPill(this.text, this.color, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(10)),
      child: Text(text, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w800)),
    );
  }
}

class SupportCard extends StatelessWidget {
  final Widget child;
  final VoidCallback? onTap;
  final Color? borderColor;
  final EdgeInsetsGeometry padding;

  const SupportCard({
    super.key,
    required this.child,
    this.onTap,
    this.borderColor,
    this.padding = const EdgeInsets.all(14),
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: double.infinity,
          padding: padding,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor ?? AppColors.hairline),
          ),
          child: child,
        ),
      ),
    );
  }
}

class SupportEmpty extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  const SupportEmpty({super.key, required this.icon, required this.title, required this.subtitle});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 46, color: AppColors.textSecondary),
            const SizedBox(height: 12),
            Text(title, style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            Text(subtitle,
                textAlign: TextAlign.center,
                style: const TextStyle(color: AppColors.textSecondary, fontSize: 12.5)),
          ],
        ),
      ),
    );
  }
}

class SupportButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final bool busy;
  const SupportButton({super.key, required this.label, required this.onPressed, this.busy = false});

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return SizedBox(
      width: double.infinity,
      height: 50,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: enabled ? const LinearGradient(colors: [AppColors.orange, AppColors.pink]) : null,
          color: enabled ? null : AppColors.chip,
          borderRadius: BorderRadius.circular(12),
        ),
        child: TextButton(
          onPressed: enabled ? onPressed : null,
          child: busy
              ? const SizedBox(
              width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
              : Text(label,
              style: TextStyle(
                color: enabled ? Colors.white : AppColors.textSecondary,
                fontWeight: FontWeight.w700,
                fontSize: 15,
              )),
        ),
      ),
    );
  }
}

InputDecoration supportField(String label, {String? hint}) => InputDecoration(
  labelText: label,
  hintText: hint,
  labelStyle: const TextStyle(color: AppColors.textSecondary),
  hintStyle: const TextStyle(color: AppColors.textSecondary),
  filled: true,
  fillColor: AppColors.card,
  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(12),
    borderSide: const BorderSide(color: AppColors.hairline),
  ),
);
