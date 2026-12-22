import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_theme.dart';
import '../../../core/session_provider.dart';
import '../api/approval_api.dart';

class WeeklyTtApprovalsTab extends ConsumerStatefulWidget {
  const WeeklyTtApprovalsTab({super.key});

  @override
  ConsumerState<WeeklyTtApprovalsTab> createState() =>
      _WeeklyTtApprovalsTabState();
}

class _WeeklyTtApprovalsTabState extends ConsumerState<WeeklyTtApprovalsTab> {
  static const List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  bool _loading = true;
  bool _submitting = false;
  String? _error;
  PendingWeeklyInbox _inbox = const PendingWeeklyInbox(
    groupedBlocks: [],
    singleClassroomReqs: [],
  );

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _dayLabel(int dayOfWeek) {
    if (dayOfWeek >= 1 && dayOfWeek <= _days.length) {
      return _days[dayOfWeek - 1];
    }
    return 'Day $dayOfWeek';
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final inbox = await ApprovalApi.fetchPendingWeekly(session);
      if (!mounted) return;
      setState(() {
        _inbox = inbox;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _runAction(Future<void> Function() action, String okMessage) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      await action();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(okMessage)),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Widget _buildTypePill(String requestType) {
    final isRemove = requestType == 'REMOVE';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isRemove ? AppTheme.roseBg : AppTheme.blueBg,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isRemove ? AppTheme.roseBorder : AppTheme.blueBorder,
        ),
      ),
      child: Text(
        requestType,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isRemove ? AppTheme.roseIcon : AppTheme.blueIcon,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, style: const TextStyle(color: Colors.red)),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    final session = ref.read(sessionProvider);
    final hasAny = _inbox.groupedBlocks.isNotEmpty ||
        _inbox.singleClassroomReqs.isNotEmpty;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '${_inbox.groupedBlocks.length} batch(es) · ${_inbox.singleClassroomReqs.length} standalone',
              style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
            ),
            TextButton.icon(
              onPressed: _submitting ? null : _load,
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('Refresh'),
            ),
          ],
        ),
        if (!hasAny)
          Padding(
            padding: const EdgeInsets.only(top: 64),
            child: Center(
              child: Text(
                'No pending weekly timetable requests.',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
          ),
        if (_inbox.groupedBlocks.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text(
            'Grouped Timetable Blocks (Same CR / Professor)',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ..._inbox.groupedBlocks.map(
            (batch) => Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${batch.sectionLabel} · ${batch.requesterName}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Text(
                          '${batch.slots.length} slot(s)',
                          style: TextStyle(
                            color: Colors.grey.shade700,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const Divider(height: 18),
                    ...batch.slots.map(
                      (slot) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${_dayLabel(slot.dayOfWeek)} ${slot.timeRange} · ${slot.subject}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Row(
                                    children: [
                                      Text(
                                        slot.roomLabel,
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Colors.grey.shade700,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      _buildTypePill(slot.requestType),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Approve slot',
                              onPressed: _submitting
                                  ? null
                                  : () => _runAction(
                                        () => ApprovalApi.approveWeeklySlot(
                                          session: session,
                                          slot: slot,
                                        ),
                                        'Approved ${slot.subject} (${_dayLabel(slot.dayOfWeek)}).',
                                      ),
                              icon: const Icon(
                                Icons.check_circle_outline,
                                color: Colors.green,
                              ),
                            ),
                            IconButton(
                              tooltip: 'Reject slot',
                              onPressed: _submitting
                                  ? null
                                  : () => _runAction(
                                        () => ApprovalApi.rejectWeeklySlot(
                                          session: session,
                                          requestId: slot.id,
                                        ),
                                        'Rejected ${slot.subject} (${_dayLabel(slot.dayOfWeek)}).',
                                      ),
                              icon: const Icon(
                                Icons.cancel_outlined,
                                color: Colors.red,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _runAction(
                                    () => ApprovalApi.approveWeeklyBatch(
                                      session: session,
                                      slots: batch.slots,
                                    ),
                                    'Approved all ${batch.slots.length} slot(s) for ${batch.sectionLabel}.',
                                  ),
                          icon: const Icon(Icons.done_all, size: 18),
                          label: const Text('Accept All'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _runAction(
                                    () => ApprovalApi.rejectWeeklyBatch(
                                      session: session,
                                      batchId: batch.batchId,
                                    ),
                                    'Rejected entire batch for ${batch.sectionLabel}.',
                                  ),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('Reject All'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
        if (_inbox.singleClassroomReqs.isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            'Single Classroom Weekly Requests',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ..._inbox.singleClassroomReqs.map(
            (slot) => Card(
              margin: const EdgeInsets.only(bottom: 10),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${slot.roomLabel} · ${_dayLabel(slot.dayOfWeek)} ${slot.timeRange}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        _buildTypePill(slot.requestType),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text('${slot.subject} · ${slot.sectionLabel}'),
                    Text('Requested by: ${slot.requesterName}'),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _runAction(
                                    () => ApprovalApi.approveWeeklySlot(
                                      session: session,
                                      slot: slot,
                                    ),
                                    'Approved ${slot.requestType} request for ${slot.roomLabel}.',
                                  ),
                          icon: const Icon(Icons.check, size: 18),
                          label: const Text('Accept'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed: _submitting
                              ? null
                              : () => _runAction(
                                    () => ApprovalApi.rejectWeeklySlot(
                                      session: session,
                                      requestId: slot.id,
                                    ),
                                    'Rejected weekly request for ${slot.roomLabel}.',
                                  ),
                          icon: const Icon(Icons.close, size: 18),
                          label: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
