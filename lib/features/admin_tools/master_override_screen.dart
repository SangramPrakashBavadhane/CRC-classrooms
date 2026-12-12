import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

/// Master Override (Admin):
/// Blocks one room or a whole floor with highest priority, shows live
/// cancellation + notification count preview, and executes atomically in Part 4.
class MasterOverrideScreen extends StatefulWidget {
  const MasterOverrideScreen({super.key});

  @override
  State<MasterOverrideScreen> createState() => _MasterOverrideScreenState();
}

class _MasterOverrideScreenState extends State<MasterOverrideScreen> {
  DateTimeRange _dateRange = DateTimeRange(
    start: DateTime.now(),
    end: DateTime.now(),
  );
  int _fromHour = 10;
  int _toHour = 13;
  bool _wholeFloor = true;
  int _selectedFloor = 2;
  final _singleRoomCtrl = TextEditingController(text: '2-1');
  final _reasonCtrl = TextEditingController(text: 'End-Sem Exam');

  @override
  void dispose() {
    _singleRoomCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDateRangePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 60)),
      initialDateRange: _dateRange,
    );
    if (picked != null) setState(() => _dateRange = picked);
  }

  // Rough live preview counts (replaced by Part 4 RPC preview)
  (int classesCount, int peopleCount) _previewImpact() {
    final days = _dateRange.duration.inDays + 1;
    final perDay = _wholeFloor
        ? (_selectedFloor == 2 ? 3 : 1)
        : (_singleRoomCtrl.text.trim() == '2-1' ? 1 : 0);
    final classes = perDay * days;
    final people = classes == 0 ? 0 : (perDay == 3 ? 2 : 1);
    return (classes, people);
  }

  @override
  Widget build(BuildContext context) {
    final startLbl = DateFormat('d MMM').format(_dateRange.start);
    final endLbl = DateFormat('d MMM yyyy').format(_dateRange.end);
    final (classesCount, peopleCount) = _previewImpact();

    return Scaffold(
      appBar: AppBar(title: const Text('Master Override')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickRange,
                    icon: const Icon(Icons.date_range, size: 18),
                    label: Text('Dates: $startLbl → $endLbl'),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _fromHour,
                          decoration: const InputDecoration(
                            labelText: 'From',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (int h = 8; h <= 17; h++)
                              DropdownMenuItem(value: h, child: Text('$h:00')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _fromHour = v);
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          value: _toHour,
                          decoration: const InputDecoration(
                            labelText: 'To',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (int h = 9; h <= 18; h++)
                              DropdownMenuItem(value: h, child: Text('$h:00')),
                          ],
                          onChanged: (v) {
                            if (v != null) setState(() => _toHour = v);
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Block entire floor'),
                    value: _wholeFloor,
                    onChanged: (v) => setState(() => _wholeFloor = v),
                  ),
                  if (_wholeFloor)
                    DropdownButtonFormField<int>(
                      value: _selectedFloor,
                      decoration: const InputDecoration(
                        labelText: 'Floor (0–6)',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (int f = 0; f <= 6; f++)
                          DropdownMenuItem(
                            value: f,
                            child: Text('Floor $f (${f}-1 to ${f}-4)'),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) setState(() => _selectedFloor = v);
                      },
                    )
                  else
                    TextField(
                      controller: _singleRoomCtrl,
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Room code (e.g. 2-1)',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _reasonCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Reason (e.g. End-Sem Exam)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // Live impact preview before confirming
          Card(
            color: Colors.amber.shade50,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded, color: Colors.amber.shade900),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '$classesCount classes in this slot will be cancelled, '
                      '$peopleCount people will be notified.',
                      style: TextStyle(
                        color: Colors.amber.shade900,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    'Override applied (BLOCKED): $classesCount cancelled, '
                    '$peopleCount notified.',
                  ),
                ),
              );
            },
            child: const Text('Book slot & notify'),
          ),
        ],
      ),
    );
  }
}
