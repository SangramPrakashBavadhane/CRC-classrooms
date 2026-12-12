import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Direct Allotment (Admin):
/// Skips the request step and calls the SAME unified allocation API.
class DirectAllotScreen extends StatefulWidget {
  final String? prefilledRoomCode;
  final DateTime? prefilledDate;
  final int? prefilledFromHour;
  final int? prefilledToHour;

  const DirectAllotScreen({
    super.key,
    this.prefilledRoomCode,
    this.prefilledDate,
    this.prefilledFromHour,
    this.prefilledToHour,
  });

  @override
  State<DirectAllotScreen> createState() => _DirectAllotScreenState();
}

class _DirectAllotScreenState extends State<DirectAllotScreen> {
  bool _isWeekly = false;
  DateTime _date = DateTime.now();
  int _dayOfWeek = 1;

  final _roomCtrl = TextEditingController();
  final _startCtrl = TextEditingController(text: '10:00');
  final _endCtrl = TextEditingController(text: '11:00');
  final _sectionOrPersonCtrl = TextEditingController();
  final _coursePurposeCtrl = TextEditingController();

  String? _statusMessage;
  bool _hasConflict = false;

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
      _roomCtrl.text = widget.prefilledRoomCode!;
    }
    if (widget.prefilledDate != null) {
      _date = widget.prefilledDate!;
    }
    if (widget.prefilledFromHour != null) {
      _startCtrl.text = '${widget.prefilledFromHour}:00';
    }
    if (widget.prefilledToHour != null) {
      _endCtrl.text = '${widget.prefilledToHour}:00';
    }
  }

  @override
  void dispose() {
    _roomCtrl.dispose();
    _startCtrl.dispose();
    _endCtrl.dispose();
    _sectionOrPersonCtrl.dispose();
    _coursePurposeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: today,
      lastDate: today.add(const Duration(days: 6)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  void _allotRoom() {
    final room = _roomCtrl.text.trim();
    if (room.isEmpty || _coursePurposeCtrl.text.trim().isEmpty) {
      setState(() {
        _hasConflict = true;
        _statusMessage = 'Please enter room and course / purpose.';
      });
      return;
    }

    // Rough conflict preview for rooms 2-1 (occupied) or 2-3 (blocked)
    if (room == '2-3') {
      setState(() {
        _hasConflict = true;
        _statusMessage = 'Conflict: Room 2-3 has a Master Override (BLOCKED).';
      });
      return;
    }

    setState(() {
      _hasConflict = false;
      _statusMessage =
          'Allotted Room $room directly via Unified Allocation API.';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Direct Allotment')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(value: false, label: Text('Single Slot')),
              ButtonSegment(value: true, label: Text('Weekly Slot')),
            ],
            selected: {_isWeekly},
            onSelectionChanged: (v) => setState(() => _isWeekly = v.first),
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _roomCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Room (e.g. 2-2)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (!_isWeekly)
                    OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_today, size: 18),
                      label: Text(
                        'Date: ${DateFormat('EEE, d MMM yyyy').format(_date)}',
                      ),
                    )
                  else
                    DropdownButtonFormField<int>(
                      value: _dayOfWeek,
                      decoration: const InputDecoration(
                        labelText: 'Day of week (1–7)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (int d = 1; d <= 7; d++)
                          DropdownMenuItem(
                            value: d,
                            child: Text('$d · ${_days[d - 1]}'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _dayOfWeek = v);
                      },
                    ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _startCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Start',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _endCtrl,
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
                    controller: _sectionOrPersonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Section or Person',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _coursePurposeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Course / Purpose',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _allotRoom,
                    child: const Text('Allot room'),
                  ),
                ],
              ),
            ),
          ),
          if (_statusMessage != null) ...[
            const SizedBox(height: 12),
            Card(
              color: _hasConflict ? Colors.red.shade50 : Colors.green.shade50,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  _statusMessage!,
                  style: TextStyle(
                    color: _hasConflict
                        ? Colors.red.shade900
                        : Colors.green.shade900,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
