import 'package:flutter/material.dart';

import '../../../core/app_theme.dart';

/// Top floating pill-shaped bar on Home (same position, new Bento styling).
class HomeTopBar extends StatelessWidget {
  final VoidCallback onMenuTap;
  final VoidCallback? onRequestsTap;
  final VoidCallback onProfileTap;

  const HomeTopBar({
    super.key,
    required this.onMenuTap,
    this.onRequestsTap,
    required this.onProfileTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: AppTheme.borderLight),
        boxShadow: const [AppTheme.softCardShadow],
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _CircleBarButton(
            icon: Icons.menu_rounded,
            tooltip: 'Menu',
            bg: AppTheme.surfaceMuted,
            iconColor: AppTheme.textPrimary,
            onTap: onMenuTap,
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (onRequestsTap != null) ...[
                _CircleBarButton(
                  icon: Icons.mark_chat_read_outlined,
                  tooltip: 'My Requests',
                  bg: AppTheme.blueBg,
                  iconColor: AppTheme.blueIcon,
                  onTap: onRequestsTap!,
                ),
                const SizedBox(width: 8),
              ],
              _CircleBarButton(
                icon: Icons.person_outline_rounded,
                tooltip: 'Profile',
                bg: AppTheme.purpleBg,
                iconColor: AppTheme.purpleIcon,
                onTap: onProfileTap,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CircleBarButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final Color bg;
  final Color iconColor;
  final VoidCallback onTap;

  const _CircleBarButton({
    required this.icon,
    required this.tooltip,
    required this.bg,
    required this.iconColor,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bg,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Tooltip(
          message: tooltip,
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(icon, size: 21, color: iconColor),
          ),
        ),
      ),
    );
  }
}
