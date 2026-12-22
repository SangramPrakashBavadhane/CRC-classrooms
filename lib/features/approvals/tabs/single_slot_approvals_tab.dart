import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/app_theme.dart';
import '../../../core/session_provider.dart';
import '../api/approval_api.dart';

class SingleSlotApprovalsTab extends ConsumerStatefulWidget {
  const SingleSlotApprovalsTab({super.key});

  @override
  ConsumerState<SingleSlotApprovalsTab> createState() =>
      _SingleSlotApprovalsTabState();
}

class _SingleSlotApprovalsTabState
    extends ConsumerState<SingleSlotApprovalsTab> {
  bool _loading = true;
  bool _submitting = false;
  String? _error;
  List<PendingSingleApproval> _requests = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final list = await ApprovalApi.fetchPendingSingleSlots(session);
      if (!mounted) return;
      setState(() {
        _requests = list;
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

  Future<void> _handleApprove(PendingSingleApproval req) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final session = ref.read(sessionProvider);
      await ApprovalApi.approveSingleSlot(session: session, req: req);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Approved ${req.building} ${req.roomCode} (${req.targetDate} ${req.timeRange}).',
          ),
        ),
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

  Future<void> _openActionDialog({
    required PendingSingleApproval req,
    required String status,
  }) async {
    final isAltRoom = status == 'ALT_ROOM_OFFERED';
    final controller = TextEditingController();
    final remark = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(
          isAltRoom
              ? 'Comment / Suggest Alt Room'
              : 'Reject Single-Slot Request',
        ),
        content: TextField(
          controller: controller,
          maxLines: 3,
          decoration: InputDecoration(
            labelText: isAltRoom ? 'Suggested room / message' : 'Rejection reason',
            hintText: isAltRoom
                ? 'e.g. Room 2-1 is occupied; please request Room 2-4 instead.'
                : 'e.g. Slot reserved for departmental event.',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: Text(isAltRoom ? 'Send Comment' : 'Reject'),
          ),
        ],
      ),
    );
    controller.dispose();

    if (remark == null) return;
    if (isAltRoom && remark.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a comment or suggested room.')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      final session = ref.read(sessionProvider);
      await ApprovalApi.rejectOrCommentSingleSlot(
        session: session,
        requestId: req.id,
        status: status,
        remark: remark.isEmpty ? 'Rejected by admin' : remark,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAltRoom
                ? 'Sent alternate room suggestion to ${req.requesterName}.'
                : 'Rejected request for ${req.building} ${req.roomCode}.',
          ),
        ),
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

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_requests.length} pending single-slot request(s)',
                style: TextStyle(color: Colors.grey.shade700, fontSize: 13),
              ),
              TextButton.icon(
                onPressed: _submitting ? null : _load,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Refresh'),
              ),
            ],
          ),
        ),
        Expanded(
          child: _requests.isEmpty
              ? Center(
                  child: Text(
                    'No pending single-slot requests.',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                  itemCount: _requests.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (_, index) {
                    final req = _requests[index];
                    return Container(
                      decoration: BoxDecoration(
                        color: AppTheme.surfaceWhite,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: req.hasConflict
                              ? AppTheme.amberBorder
                              : AppTheme.borderLight,
                        ),
                        boxShadow: const [AppTheme.softCardShadow],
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
                                    '${req.building} Room ${req.roomCode} · ${req.targetDate}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppTheme.textPrimary,
                                    ),
                                  ),
                                ),
                                if (req.hasConflict)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppTheme.amberBg,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppTheme.amberBorder,
                                      ),
                                    ),
                                    child: const Text(
                                      'Slot Conflict',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: AppTheme.amberIcon,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text('Time: ${req.timeRange}'),
                            Text('Purpose / Subject: ${req.purpose}'),
                            Text('Section: ${req.sectionLabel}'),
                            Text('Requested by: ${req.requesterName}'),
                            Text('In-charges: ${req.inchargeNames}'),
                            if (req.remark != null &&
                                req.remark!.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text(
                                'Last comment: ${req.remark}',
                                style: TextStyle(
                                  color: Colors.blue.shade800,
                                  fontStyle: FontStyle.italic,
                                ),
                              ),
                            ],
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                FilledButton.icon(
                                  onPressed: _submitting || req.hasConflict
                                      ? null
                                      : () => _handleApprove(req),
                                  icon: const Icon(Icons.check, size: 18),
                                  label: const Text('Accept'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _submitting
                                      ? null
                                      : () => _openActionDialog(
                                            req: req,
                                            status: 'REJECTED',
                                          ),
                                  icon: const Icon(Icons.close, size: 18),
                                  label: const Text('Reject'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _submitting
                                      ? null
                                      : () => _openActionDialog(
                                            req: req,
                                            status: 'ALT_ROOM_OFFERED',
                                          ),
                                  icon: const Icon(
                                    Icons.chat_bubble_outline,
                                    size: 18,
                                  ),
                                  label: const Text('Comment / Alt Room'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
