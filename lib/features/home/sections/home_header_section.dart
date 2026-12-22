import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/app_theme.dart';

/// Area ABOVE the center rectangle on Home (same position, new Bento styling).
class HomeHeaderSection extends StatelessWidget {
  final String displayName;
  final String roleLabel;
  final String? sectionLabel;

  const HomeHeaderSection({
    super.key,
    required this.displayName,
    required this.roleLabel,
    this.sectionLabel,
  });

  @override
  Widget build(BuildContext context) {
    final todayText = DateFormat('EEEE, d MMM yyyy').format(DateTime.now());
    final subtitle = sectionLabel != null
        ? sectionLabel!
        : 'Classroom Complex, VNIT Nagpur';

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppTheme.blueBg,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: AppTheme.blueBorder),
                ),
                child: Text(
                  roleLabel,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.blueIcon,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Text(
                todayText,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppTheme.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Welcome, $displayName',
            style: const TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w700,
              color: AppTheme.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: const TextStyle(
              fontSize: 13,
              color: AppTheme.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}
