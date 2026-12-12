import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../models/room.dart';
import '../../services/room_services.dart';

enum _SlotState { free, occupied, maintenance, blocked }

class _RoughClassItem {
  final String subject;
  final String section;
  final String roomCode;
  final int startHour;
  final int endHour;
  final bool isLiveNow;

  const _RoughClassItem({
    required this.subject,
    required this.section,
    required this.roomCode,
    required this.startHour,
    required this.endHour,
    this.isLiveNow = false,
  });
}

/// Today's Schedule (everyone):
/// 1) Date switcher (Today -> +6 days)
/// 2) "Today's classes" cards (subject, time, room, section, Live badge)
/// 3) "All rooms" floor (0..6) x hours (8..17) matrix grid
class TodayScheduleScreen extends StatefulWidget {
  const TodayScheduleScreen({super.key});

  @override
  State<TodayScheduleScreen> createState() => _TodayScheduleScreenState();
}

class _TodayScheduleScreenState extends State<TodayScheduleScreen> {
  DateTime _selectedDate = DateTime.now();
  int _selectedFloor = 2;
  List<Room> _allRooms = [];
  bool _loadingRooms = true;

  static const List<int> _hours = [8, 9, 10, 11, 12, 13, 14, 15, 16, 17];

  // Sample classes for Rough UI preview (replaced by Part 4 scheduled_slots RPC)
  static const List<_RoughClassItem> _sampleClasses = [
    _RoughClassItem(
      subject: 'Data Structures',
      section: 'CSE Sem 3 · Sec B',
      roomCode: '2-1',
      startHour: 10,
      endHour: 11,
      isLiveNow: true,
    ),
    _RoughClassItem(
      subject: 'Digital Logic Design',
      section: 'ECE Sem 3 · Sec A',
      roomCode: '2-2',
      startHour: 11,
      endHour: 12,
    ),
    _RoughClassItem(
      subject: 'Operating Systems',
      section: 'CSE Sem 5 · Sec A',
      roomCode: '3-1',
      startHour: 14,
      endHour: 15,
    ),
    _RoughClassItem(
      subject: 'Engineering Mechanics',
      section: 'MECH Sem 1 · Sec A',
      roomCode: '0-2',
      startHour: 9,
      endHour: 10,
    ),
  ];

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  Future<void> _loadRooms() async {
    try {
      final rooms = await RoomService().fetchAllRooms();
      if (!mounted) return;
      setState(() {
        _allRooms = rooms;
        _loadingRooms = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadingRooms = false);
    }
  }

  /// Precedence: Maintenance > Master Override (Blocked) > Active Allotment (Occupied) > Free
  _SlotState _cellState(Room room, int hour) {
    if (!room.isActivePermanent || room.roomCode == '2-4') {
      return _SlotState.maintenance;
    }
    if (room.roomCode == '2-3' && hour >= 14 && hour <= 16) {
      return _SlotState.blocked;
    }
    final hasClass = _sampleClasses.any(
      (c) => c.roomCode == room.roomCode && hour >= c.startHour && hour < c.endHour,
    );
    return hasClass ? _SlotState.occupied : _SlotState.free;
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 6)),
    );
    if (picked != null) setState(() => _selectedDate = picked);
  }

  @override
  Widget build(BuildContext context) {
    final dateLabel = DateFormat('EEE, d MMM yyyy').format(_selectedDate);
    final floorRooms = _allRooms
        .where((r) => r.floorNumber == _selectedFloor)
        .toList();

    return Scaffold(
      appBar: AppBar(title: const Text("Today's Schedule")),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Date switcher bar
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _pickDate,
                  icon: const Icon(Icons.calendar_today, size: 18),
                  label: Text(dateLabel),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                tooltip: 'Previous day',
                onPressed: () {
                  final now = DateTime.now();
                  final today = DateTime(now.year, now.month, now.day);
                  final prev = _selectedDate.subtract(const Duration(days: 1));
                  if (!prev.isBefore(today)) {
                    setState(() => _selectedDate = prev);
                  }
                },
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                tooltip: 'Next day',
                onPressed: () {
                  final now = DateTime.now();
                  final maxDay = DateTime(now.year, now.month, now.day)
                      .add(const Duration(days: 6));
                  final next = _selectedDate.add(const Duration(days: 1));
                  if (!next.isAfter(maxDay)) {
                    setState(() => _selectedDate = next);
                  }
                },
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Section 1: Today's classes (in-charge name & phone hidden from everyone)
          Text(
            "Today's classes (${_sampleClasses.length})",
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final item in _sampleClasses)
            Card(
              child: ListTile(
                title: Text('${item.subject} · Room ${item.roomCode}'),
                subtitle: Text(
                  '${item.section} · ${item.startHour}:00–${item.endHour}:00',
                ),
                trailing: item.isLiveNow
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.red.shade100,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'LIVE',
                          style: TextStyle(
                            color: Colors.red.shade900,
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      )
                    : null,
              ),
            ),

          const SizedBox(height: 20),

          // Section 2: All rooms matrix (Floor 0-6, Hours 8-17)
          Text('All rooms', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int f = 0; f <= 6; f++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: ChoiceChip(
                      label: Text('Floor $f'),
                      selected: _selectedFloor == f,
                      onSelected: (_) => setState(() => _selectedFloor = f),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            runSpacing: 4,
            children: const [
              _LegendDot(color: AppTheme.statusFree, label: 'Free'),
              _LegendDot(color: AppTheme.statusOccupied, label: 'Occupied'),
              _LegendDot(color: AppTheme.statusMaintenance, label: 'Maintenance'),
              _LegendDot(color: AppTheme.statusBlocked, label: 'Blocked'),
            ],
          ),
          const SizedBox(height: 10),

          if (_loadingRooms)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            )
          else if (floorRooms.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No rooms loaded for this floor.'),
              ),
            )
          else
            Card(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Hour headers 8..17
                    Row(
                      children: [
                        const SizedBox(
                          width: 56,
                          child: Text(
                            'Room',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                        for (final h in _hours)
                          Container(
                            width: 38,
                            alignment: Alignment.center,
                            child: Text(
                              '$h',
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
                    const Divider(),
                    for (final room in floorRooms)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Row(
                          children: [
                            SizedBox(
                              width: 56,
                              child: Text(
                                room.roomCode,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            for (final h in _hours)
                              _MatrixCell(state: _cellState(room, h)),
                          ],
                        ),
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

class _MatrixCell extends StatelessWidget {
  final _SlotState state;

  const _MatrixCell({required this.state});

  @override
  Widget build(BuildContext context) {
    final (Color bg, String label) = switch (state) {
      _SlotState.free => (AppTheme.statusFree, 'F'),
      _SlotState.occupied => (AppTheme.statusOccupied, 'O'),
      _SlotState.maintenance => (AppTheme.statusMaintenance, 'M'),
      _SlotState.blocked => (AppTheme.statusBlocked, 'B'),
    };
    return Container(
      width: 34,
      height: 28,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(label, style: const TextStyle(fontSize: 12)),
      ],
    );
  }
}
