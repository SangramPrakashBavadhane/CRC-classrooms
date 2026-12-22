import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

/// Fixed bottom action bar with 2 equal gradient pill buttons:
/// "Single Slot" (Blue→Indigo) and "Book a TT" (Teal→Emerald).
/// Same position, styled per `ui_theme_design_system_guide.md`.
class HomeBottomCta extends StatelessWidget {
  final VoidCallback? onSingleSlotPressed;
  final VoidCallback? onBookTtPressed;

  const HomeBottomCta({
    super.key,
    this.onSingleSlotPressed,
    this.onBookTtPressed,
  });

  @override
  Widget build(BuildContext context) {
    if (onSingleSlotPressed == null && onBookTtPressed == null) {
      return const SizedBox.shrink();
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      decoration: const BoxDecoration(
        color: AppTheme.canvasBg,
        border: Border(
          top: BorderSide(color: AppTheme.borderLight, width: 1),
        ),
      ),
      child: Row(
        children: [
          if (onSingleSlotPressed != null)
            Expanded(
              child: _GradientPillButton(
                label: 'Single Slot',
                icon: Icons.add_box_outlined,
                gradient: AppTheme.blueIndigoGradient,
                shadow: AppTheme.blueGlowShadow,
                onTap: onSingleSlotPressed!,
              ),
            ),
          if (onSingleSlotPressed != null && onBookTtPressed != null)
            const SizedBox(width: 12),
          if (onBookTtPressed != null)
            Expanded(
              child: _GradientPillButton(
                label: 'Book a TT',
                icon: Icons.date_range_rounded,
                gradient: AppTheme.tealEmeraldGradient,
                shadow: AppTheme.tealGlowShadow,
                onTap: onBookTtPressed!,
              ),
            ),
        ],
      ),
    );
  }
}

class _GradientPillButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final LinearGradient gradient;
  final BoxShadow shadow;
  final VoidCallback onTap;

  const _GradientPillButton({
    required this.label,
    required this.icon,
    required this.gradient,
    required this.shadow,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        gradient: gradient,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [shadow],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 19),
              const SizedBox(width: 7),
              Text(
                label,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
