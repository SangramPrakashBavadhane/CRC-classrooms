import 'package:flutter/material.dart';

import '../../core/app_theme.dart';

/// UI model representing one scheduled class row from `scheduled_slots`.
class MyClassItem {
  final String slotId;
  final String courseOrSubject;
  final String roomLabel;
  final String sectionLabel;
  final String sourceType; // 'WEEKLY' | 'SINGLE'
  final String slotDate; // 'yyyy-MM-dd'
  final int startMinutes;
  final int endMinutes;
  final String timeRange;
  final String inchargeLabel;
  final bool isToggledOff;

  const MyClassItem({
    required this.slotId,
    required this.courseOrSubject,
    required this.roomLabel,
    required this.sectionLabel,
    required this.sourceType,
    required this.slotDate,
    required this.startMinutes,
    required this.endMinutes,
    required this.timeRange,
    required this.inchargeLabel,
    required this.isToggledOff,
  });

  MyClassItem copyWith({bool? isToggledOff}) {
    return MyClassItem(
      slotId: slotId,
      courseOrSubject: courseOrSubject,
      roomLabel: roomLabel,
      sectionLabel: sectionLabel,
      sourceType: sourceType,
      slotDate: slotDate,
      startMinutes: startMinutes,
      endMinutes: endMinutes,
      timeRange: timeRange,
      inchargeLabel: inchargeLabel,
      isToggledOff: isToggledOff ?? this.isToggledOff,
    );
  }
}

/// Reusable card widget for one class on the My Classes page,
/// including the fair-warning confirmation alert before cancelling.
class MyClassCard extends StatelessWidget {
  final MyClassItem item;
  final bool isToday;
  final int nowMinutes;
  final bool busy;
  final VoidCallback? onCancelConfirmed;

  const MyClassCard({
    super.key,
    required this.item,
    required this.isToday,
    required this.nowMinutes,
    this.busy = false,
    this.onCancelConfirmed,
  });

  bool get _isCompleted =>
      !item.isToggledOff && isToday && nowMinutes >= item.endMinutes;

  bool get _isLive =>
      !item.isToggledOff &&
      isToday &&
      nowMinutes >= item.startMinutes &&
      nowMinutes < item.endMinutes;

  Future<void> _showCancelWarningDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Cancel this class?'),
          ],
        ),
        content: Text(
          '${item.courseOrSubject}\n'
          '${item.roomLabel} · ${item.timeRange}\n\n'
          'Fair warning: Once you cancel this class, you CANNOT turn it back ON. '
          'The room will immediately become free for others, and you will have to '
          'submit a new booking request if you need the room again.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Class'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Yes, Cancel Class'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      onCancelConfirmed?.call();
    }
  }

  Widget _buildStatusPill() {
    if (item.isToggledOff) {
      return _pill(
        label: 'Cancelled',
        bg: AppTheme.roseBg,
        border: AppTheme.roseBorder,
        fg: AppTheme.roseIcon,
      );
    }
    if (_isCompleted) {
      return _pill(
        label: 'Completed',
        bg: AppTheme.surfaceMuted,
        border: AppTheme.borderLight,
        fg: AppTheme.textSecondary,
      );
    }
    if (_isLive) {
      return _pill(
        label: 'Live Now',
        bg: AppTheme.emeraldBg,
        border: AppTheme.emeraldBorder,
        fg: AppTheme.emeraldIcon,
      );
    }
    return _pill(
      label: 'Scheduled',
      bg: AppTheme.blueBg,
      border: AppTheme.blueBorder,
      fg: AppTheme.blueIcon,
    );
  }

  Widget _pill({
    required String label,
    required Color bg,
    required Color border,
    required Color fg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCancel = !item.isToggledOff && !_isCompleted && !busy;

    return Container(
      decoration: BoxDecoration(
        color: item.isToggledOff
            ? const Color(0xFFFFF5F5)
            : _isCompleted
                ? AppTheme.surfaceMuted
                : AppTheme.surfaceWhite,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: item.isToggledOff
              ? AppTheme.roseBorder
              : _isLive
                  ? AppTheme.emeraldBorder
                  : AppTheme.borderLight,
        ),
        boxShadow: item.isToggledOff || _isCompleted
            ? null
            : const [AppTheme.softCardShadow],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.courseOrSubject,
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      decoration: item.isToggledOff
                          ? TextDecoration.lineThrough
                          : null,
                      color: item.isToggledOff
                          ? Colors.grey.shade600
                          : Colors.black87,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                _buildStatusPill(),
              ],
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 14,
              runSpacing: 6,
              children: [
                _meta(Icons.access_time, item.timeRange),
                _meta(Icons.meeting_room_outlined, item.roomLabel),
                _meta(
                  Icons.repeat,
                  item.sourceType,
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Section: ${item.sectionLabel}',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade800),
            ),
            Text(
              'In-charge: ${item.inchargeLabel}',
              style: TextStyle(fontSize: 13, color: Colors.grey.shade700),
            ),
            const SizedBox(height: 12),
            if (item.isToggledOff)
              Text(
                'Cancelled for ${item.slotDate} — Room is now free.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Colors.red.shade700,
                ),
              )
            else if (_isCompleted)
              Text(
                'Class time has ended (IST).',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              )
            else
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: const Color(0xFFFEF2F2),
                    foregroundColor: AppTheme.roseIcon,
                    side: const BorderSide(color: AppTheme.roseBorder),
                  ),
                  onPressed:
                      canCancel ? () => _showCancelWarningDialog(context) : null,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Cancel Class'),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _meta(IconData icon, String text) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 15, color: Colors.grey.shade700),
        const SizedBox(width: 4),
        Text(
          text,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: Colors.grey.shade800,
          ),
        ),
      ],
    );
  }
}
