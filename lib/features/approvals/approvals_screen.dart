import 'package:flutter/material.dart';

class _PendingSingle {
  final String id;
  final String room;
  final String date;
  final String time;
  final String requester;
  final String purpose;
  String status;
  String? suggestedRoom;

  _PendingSingle({
    required this.id,
    required this.room,
    required this.date,
    required this.time,
    required this.requester,
    required this.purpose,
    this.status = 'PENDING',
    this.suggestedRoom,
  });
}

/// Approvals (Admin):
/// Inbox of PENDING single-slot and weekly timetable requests.
class ApprovalsScreen extends StatefulWidget {
  const ApprovalsScreen({super.key});

  @override
  State<ApprovalsScreen> createState() => _ApprovalsScreenState();
}

class _ApprovalsScreenState extends State<ApprovalsScreen> {
  final List<_PendingSingle> _singlePending = [
    _PendingSingle(
      id: 'p-1',
      room: '3-2',
      date: 'Fri 12 Dec',
      time: '11:00–12:00',
      requester: 'Rohan Deshmukh (CR)',
      purpose: 'Extra class · DSA',
    ),
    _PendingSingle(
      id: 'p-2',
      room: '2-1',
      date: 'Sat 13 Dec',
      time: '14:00–16:00',
      requester: 'Dr. S. Kulkarni',
      purpose: 'Project viva',
    ),
  ];

  String _weeklyBatchStatus = 'PENDING';
  static const List<String> _batchSlots = [
    'Mon 10:00–11:00 · DSA · Room 2-1',
    'Tue 09:00–10:00 · OS · Room 2-3',
    'Thu 14:00–15:00 · DBMS · Room 3-2',
    'Fri 11:00–12:00 · CN · Room 2-2',
  ];

  Future<void> _rejectWithRemark(_PendingSingle item) async {
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reject Room ${item.room}'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Remark (optional)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Reject')),
        ],
      ),
    );
    ctrl.dispose();
    if (ok == true) setState(() => item.status = 'REJECTED');
  }

  Future<void> _offerAltRoom(_PendingSingle item) async {
    final ctrl = TextEditingController(text: '3-4');
    final suggested = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Suggest Alternate Room'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(
            labelText: 'Suggested room code (e.g. 3-4)',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Send Offer'),
          ),
        ],
      ),
    );
    ctrl.dispose();
    if (suggested != null && suggested.isNotEmpty) {
      setState(() {
        item.status = 'ALT_ROOM_OFFERED';
        item.suggestedRoom = suggested;
      });
    }
  }

  void _reviewBatch() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('CSE Sem 3 · Weekly Slots'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final s in _batchSlots)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Text('• $s'),
              ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close')),
          FilledButton(
            onPressed: () {
              Navigator.pop(ctx);
              setState(() => _weeklyBatchStatus = 'APPROVED');
            },
            child: const Text('Approve all'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Approvals')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            'Single-Slot Requests',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final item in _singlePending)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Room ${item.room} · ${item.date} · ${item.time}',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        Chip(
                          label: Text(item.status),
                          visualDensity: VisualDensity.compact,
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text('By: ${item.requester}'),
                    Text('Purpose: ${item.purpose}'),
                    if (item.suggestedRoom != null)
                      Text('Suggested alternate: Room ${item.suggestedRoom}'),
                    if (item.status == 'PENDING') ...[
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        children: [
                          FilledButton(
                            onPressed: () {
                              setState(() => item.status = 'APPROVED');
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Approved via Unified Allocation API.',
                                  ),
                                ),
                              );
                            },
                            child: const Text('Approve'),
                          ),
                          OutlinedButton(
                            onPressed: () => _rejectWithRemark(item),
                            child: const Text('Reject'),
                          ),
                          OutlinedButton(
                            onPressed: () => _offerAltRoom(item),
                            child: const Text('Alt room'),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Weekly Timetable Requests',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'CSE Sem 3 · Sec B (${_batchSlots.length} slots)',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Chip(
                        label: Text(_weeklyBatchStatus),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (_weeklyBatchStatus == 'PENDING')
                    Row(
                      children: [
                        FilledButton(
                          onPressed: () =>
                              setState(() => _weeklyBatchStatus = 'APPROVED'),
                          child: const Text('Approve all'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _reviewBatch,
                          child: const Text('Review'),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
