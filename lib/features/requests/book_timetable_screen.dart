import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';

class _RoughSingleReq {
  final String id;
  final String roomCode;
  final DateTime date;
  final String timeRange;
  final String purpose;
  String status;
  String? suggestedRoom;
  String? parentRequestId;

  _RoughSingleReq({
    required this.id,
    required this.roomCode,
    required this.date,
    required this.timeRange,
    required this.purpose,
    required this.status,
    this.suggestedRoom,
    this.parentRequestId,
  });
}

class _DraftWeeklySlot {
  final int day;
  final String start;
  final String end;
  final String subject;
  final String professor;
  final String room;
  bool removalRequested;

  _DraftWeeklySlot({
    required this.day,
    required this.start,
    required this.end,
    required this.subject,
    required this.professor,
    required this.room,
    this.removalRequested = false,
  });
}

/// Book / Timetable (CR, Professor, Admin):
/// Segmented control with 2 modes:
/// - Ts: Single slot (full form + My requests + Alt room Accept/Reject)
/// - Tb: Bulk timetable (half form with CR section locked + draft list + approved TT)
class BookTimetableScreen extends ConsumerStatefulWidget {
  final String? prefilledRoomCode;
  final DateTime? prefilledDate;
  final int? prefilledFromHour;
  final int? prefilledToHour;

  const BookTimetableScreen({
    super.key,
    this.prefilledRoomCode,
    this.prefilledDate,
    this.prefilledFromHour,
    this.prefilledToHour,
  });

  @override
  ConsumerState<BookTimetableScreen> createState() =>
      _BookTimetableScreenState();
}

class _BookTimetableScreenState extends ConsumerState<BookTimetableScreen> {
  int _mode = 0; // 0 = Ts (Single slot), 1 = Tb (Bulk timetable)

  // Ts (Single slot) controllers — blank unless prefilled from Find a Room
  DateTime? _singleDate;
  final _singleStartCtrl = TextEditingController();
  final _singleEndCtrl = TextEditingController();
  final _singleRoomCtrl = TextEditingController();
  final _singleSectionCtrl = TextEditingController();
  final _singlePurposeCtrl = TextEditingController();
  final _singleInchargeCtrl = TextEditingController();

  // Tb (Bulk timetable) controllers — section auto-filled & locked
  int _tbDay = 1;
  final _tbStartCtrl = TextEditingController(text: '10:00');
  final _tbEndCtrl = TextEditingController(text: '11:00');
  final _tbSubjectCtrl = TextEditingController();
  final _tbProfCtrl = TextEditingController();
  final _tbRoomCtrl = TextEditingController();

  final List<_RoughSingleReq> _myRequests = [
    _RoughSingleReq(
      id: 'req-1',
      roomCode: '3-2',
      date: DateTime.now().add(const Duration(days: 1)),
      timeRange: '11:00–12:00',
      purpose: 'Extra class',
      status: 'PENDING',
    ),
    _RoughSingleReq(
      id: 'req-2',
      roomCode: '4-1',
      date: DateTime.now().add(const Duration(days: 2)),
      timeRange: '09:00–10:00',
      purpose: 'Quiz revision',
      status: 'ALT_ROOM_OFFERED',
      suggestedRoom: '3-4',
    ),
  ];

  final List<_DraftWeeklySlot> _draftSlots = [];
  final List<_DraftWeeklySlot> _approvedSlots = [
    _DraftWeeklySlot(
      day: 1,
      start: '10:00',
      end: '11:00',
      subject: 'Data Structures',
      professor: 'Dr. S. Kulkarni',
      room: '2-1',
    ),
    _DraftWeeklySlot(
      day: 4,
      start: '14:00',
      end: '15:00',
      subject: 'DBMS',
      professor: 'Prof. R. Verma',
      room: '3-2',
    ),
  ];

  static const List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void initState() {
    super.initState();
    if (widget.prefilledRoomCode != null) {
      _singleRoomCtrl.text = widget.prefilledRoomCode!;
    }
    if (widget.prefilledDate != null) {
      _singleDate = widget.prefilledDate;
    }
    if (widget.prefilledFromHour != null) {
      _singleStartCtrl.text = '${widget.prefilledFromHour}:00';
    }
    if (widget.prefilledToHour != null) {
      _singleEndCtrl.text = '${widget.prefilledToHour}:00';
    }
  }

  @override
  void dispose() {
    _singleStartCtrl.dispose();
    _singleEndCtrl.dispose();
    _singleRoomCtrl.dispose();
    _singleSectionCtrl.dispose();
    _singlePurposeCtrl.dispose();
    _singleInchargeCtrl.dispose();
    _tbStartCtrl.dispose();
    _tbEndCtrl.dispose();
    _tbSubjectCtrl.dispose();
    _tbProfCtrl.dispose();
    _tbRoomCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickSingleDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _singleDate ?? today,
      firstDate: today,
      lastDate: today.add(const Duration(days: 6)),
    );
    if (picked != null) setState(() => _singleDate = picked);
  }

  void _sendSingleRequest() {
    if (_singleDate == null ||
        _singleRoomCtrl.text.trim().isEmpty ||
        _singleStartCtrl.text.trim().isEmpty ||
        _singleEndCtrl.text.trim().isEmpty ||
        _singlePurposeCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill date, time, room, and purpose.')),
      );
      return;
    }
    setState(() {
      _myRequests.insert(
        0,
        _RoughSingleReq(
          id: 'req-${_myRequests.length + 1}',
          roomCode: _singleRoomCtrl.text.trim(),
          date: _singleDate!,
          timeRange:
              '${_singleStartCtrl.text.trim()}–${_singleEndCtrl.text.trim()}',
          purpose: _singlePurposeCtrl.text.trim(),
          status: 'PENDING',
        ),
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Single-slot request submitted (PENDING).')),
    );
  }

  void _respondAltRoom(_RoughSingleReq req, bool accept) {
    setState(() {
      if (!accept) {
        req.status = 'REJECTED';
      } else {
        req.status = 'ALT_ACCEPTED';
        _myRequests.insert(
          0,
          _RoughSingleReq(
            id: 'req-${_myRequests.length + 1}',
            roomCode: req.suggestedRoom!,
            date: req.date,
            timeRange: req.timeRange,
            purpose: req.purpose,
            status: 'PENDING',
            parentRequestId: req.id,
          ),
        );
      }
    });
  }

  void _addToDraftList() {
    if (_tbSubjectCtrl.text.trim().isEmpty || _tbRoomCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter subject and room before adding.')),
      );
      return;
    }
    setState(() {
      _draftSlots.add(
        _DraftWeeklySlot(
          day: _tbDay,
          start: _tbStartCtrl.text.trim(),
          end: _tbEndCtrl.text.trim(),
          subject: _tbSubjectCtrl.text.trim(),
          professor: _tbProfCtrl.text.trim().isEmpty
              ? 'Assigned Faculty'
              : _tbProfCtrl.text.trim(),
          room: _tbRoomCtrl.text.trim(),
        ),
      );
      _tbSubjectCtrl.clear();
      _tbRoomCtrl.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final canBulk = session.hasPower(AppPowers.requestWeeklyTimetable);
    final activeMode = canBulk ? _mode : 0;

    return Scaffold(
      appBar: AppBar(title: const Text('Book / Timetable')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (canBulk) ...[
            SegmentedButton<int>(
              segments: const [
                ButtonSegment(value: 0, label: Text('Single Slot (Ts)')),
                ButtonSegment(value: 1, label: Text('Bulk Timetable (Tb)')),
              ],
              selected: {activeMode},
              onSelectionChanged: (v) => setState(() => _mode = v.first),
            ),
            const SizedBox(height: 16),
          ],
          if (activeMode == 0)
            _buildSingleSlotView()
          else
            _buildBulkTimetableView(session.crSectionLabel),
        ],
      ),
    );
  }

  Widget _buildSingleSlotView() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Full Form (nothing auto-filled)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _pickSingleDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(
                    _singleDate == null
                        ? 'Select date (Today to +6 days)'
                        : DateFormat('EEE, d MMM yyyy').format(_singleDate!),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _singleStartCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Start (e.g. 11:00)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _singleEndCtrl,
                        decoration: const InputDecoration(
                          labelText: 'End (e.g. 12:00)',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _singleRoomCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Room (e.g. 3-2)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _singleSectionCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Section (e.g. CSE Sem 3 Sec B)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _singlePurposeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Purpose / Subject',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _singleInchargeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'In-charge person',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: _sendSingleRequest,
                  child: const Text('Send request'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Text('My requests', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        for (final req in _myRequests)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Room ${req.roomCode} · ${DateFormat('EEE d MMM').format(req.date)} · ${req.timeRange}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      Chip(
                        label: Text(req.status),
                        visualDensity: VisualDensity.compact,
                      ),
                    ],
                  ),
                  Text('Purpose: ${req.purpose}'),
                  if (req.parentRequestId != null)
                    Text(
                      'Linked to original request (${req.parentRequestId})',
                      style: const TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                  if (req.status == 'ALT_ROOM_OFFERED' &&
                      req.suggestedRoom != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      'Admin suggested Room ${req.suggestedRoom}',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        FilledButton(
                          onPressed: () => _respondAltRoom(req, true),
                          child: Text('Accept ${req.suggestedRoom}'),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: () => _respondAltRoom(req, false),
                          child: const Text('Reject'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildBulkTimetableView(String? crSection) {
    final lockedSection = crSection ?? 'CSE · Year 2 · Sem 3 · Sec B';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Section (auto-filled & locked)',
                    border: OutlineInputBorder(),
                    suffixIcon: Icon(Icons.lock_outline, size: 18),
                  ),
                  child: Text(lockedSection),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<int>(
                  value: _tbDay,
                  decoration: const InputDecoration(
                    labelText: 'Day (1–7)',
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (int d = 1; d <= 7; d++)
                      DropdownMenuItem(value: d, child: Text('$d · ${_days[d - 1]}')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _tbDay = v);
                  },
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _tbStartCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Start',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _tbEndCtrl,
                        decoration: const InputDecoration(
                          labelText: 'End',
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _tbSubjectCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Subject',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _tbProfCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Professor / In-charge',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _tbRoomCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Room (e.g. 2-1)',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _addToDraftList,
                  child: const Text('+ Add to list'),
                ),
                if (_draftSlots.isNotEmpty) ...[
                  const Divider(height: 22),
                  Text('Draft list (${_draftSlots.length} slots)'),
                  for (final s in _draftSlots)
                    ListTile(
                      dense: true,
                      title: Text('${_days[s.day - 1]} ${s.start}–${s.end} · ${s.subject}'),
                      subtitle: Text('Room ${s.room} · ${s.professor}'),
                      trailing: IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () => setState(() => _draftSlots.remove(s)),
                      ),
                    ),
                  const SizedBox(height: 8),
                  FilledButton(
                    onPressed: () {
                      final count = _draftSlots.length;
                      setState(() => _draftSlots.clear());
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Submitted $count weekly slots for Admin approval.',
                          ),
                        ),
                      );
                    },
                    child: const Text('Submit whole timetable'),
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Approved timetable',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            TextButton.icon(
              onPressed: () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Use the form above to add a new weekly class.'),
                  ),
                );
              },
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add new weekly class'),
            ),
          ],
        ),
        for (final slot in _approvedSlots)
          Card(
            child: ListTile(
              title: Text(
                '${_days[slot.day - 1]} ${slot.start}–${slot.end} · ${slot.subject}',
              ),
              subtitle: Text('Room ${slot.room} · ${slot.professor}'),
              trailing: TextButton(
                onPressed: slot.removalRequested
                    ? null
                    : () => setState(() => slot.removalRequested = true),
                child: Text(
                  slot.removalRequested ? 'Removal Pending' : 'Request removal',
                ),
              ),
            ),
          ),
      ],
    );
  }
}
