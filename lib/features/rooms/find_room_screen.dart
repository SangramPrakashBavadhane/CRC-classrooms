import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/app_theme.dart';
import '../../core/powers.dart';
import '../../core/session_provider.dart';
import '../../models/room.dart';
import '../../services/room_services.dart';
import '../admin_tools/direct_allot_screen.dart';
import '../requests/book_timetable_screen.dart';

/// Find a Room (everyone):
/// Filters by date (Today..+6d), from/to time, floor (All or 0..6), min capacity.
/// Result actions adapt strictly to powers:
/// - requestSingleSlot -> "Request" (prefills Book/Timetable in Ts mode)
/// - directAllot       -> "Allot now" (prefills Direct Allotment)
/// - Normal User       -> no action buttons
class FindRoomScreen extends ConsumerStatefulWidget {
  const FindRoomScreen({super.key});

  @override
  ConsumerState<FindRoomScreen> createState() => _FindRoomScreenState();
}

class _FindRoomScreenState extends ConsumerState<FindRoomScreen> {
  DateTime _selectedDate = DateTime.now();
  int _fromHour = 10;
  int _toHour = 12;
  int? _floorFilter; // null = All floors
  final _minCapController = TextEditingController(text: '30');

  List<Room> _allRooms = [];
  List<Room> _results = [];
  bool _searched = false;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRooms();
  }

  @override
  void dispose() {
    _minCapController.dispose();
    super.dispose();
  }

  Future<void> _loadRooms() async {
    try {
      final rooms = await RoomService().fetchAllRooms();
      if (!mounted) return;
      setState(() {
        _allRooms = rooms;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  void _findRooms() {
    final minCap = int.tryParse(_minCapController.text.trim()) ?? 0;
    if (_toHour <= _fromHour) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('To-time must be after From-time.')),
      );
      return;
    }

    // Rough simulation: excludes rooms 2-1 (10-11), 2-3 (14-16 blocked), 2-4 (maintenance)
    final filtered = _allRooms.where((r) {
      if (!r.isActivePermanent || r.roomCode == '2-4') return false;
      if (_floorFilter != null && r.floorNumber != _floorFilter) return false;
      if (r.capacity < minCap) return false;
      if (r.roomCode == '2-1' && _fromHour < 11 && _toHour > 10) return false;
      if (r.roomCode == '2-3' && _fromHour < 16 && _toHour > 14) return false;
      return true;
    }).toList();

    setState(() {
      _results = filtered;
      _searched = true;
    });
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
    final session = ref.watch(sessionProvider);
    final canRequest = session.hasPower(AppPowers.requestSingleSlot);
    final canAllot = session.hasPower(AppPowers.directAllot);

    return Scaffold(
      appBar: AppBar(title: const Text('Find a Room')),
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
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(
                      'Date: ${DateFormat('EEE, d MMM yyyy').format(_selectedDate)}',
                    ),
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
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<int?>(
                          value: _floorFilter,
                          decoration: const InputDecoration(
                            labelText: 'Floor',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem(value: null, child: Text('All Floors')),
                            for (int f = 0; f <= 6; f++)
                              DropdownMenuItem(value: f, child: Text('Floor $f')),
                          ],
                          onChanged: (v) => setState(() => _floorFilter = v),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _minCapController,
                          keyboardType: TextInputType.number,
                          decoration: const InputDecoration(
                            labelText: 'Min Capacity',
                            border: OutlineInputBorder(),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: _loading ? null : _findRooms,
                    icon: const Icon(Icons.search),
                    label: Text(_loading ? 'Loading rooms...' : 'Find rooms'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),

          if (_searched) ...[
            Text(
              'Free for $_fromHour:00–$_toHour:00 (${_results.length} rooms)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            if (_results.isEmpty)
              const Card(
                child: Padding(
                  padding: EdgeInsets.all(16),
                  child: Text('No rooms match your filter for this window.'),
                ),
              ),
            for (final r in _results)
              Card(
                child: ListTile(
                  title: Text('Room ${r.roomCode}'),
                  subtitle: Text(
                    'Floor ${r.floorNumber} · Capacity ${r.capacity}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.statusFreeBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Text(
                          'Free',
                          style: TextStyle(
                            color: AppTheme.statusFree,
                            fontWeight: FontWeight.bold,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      if (canRequest) ...[
                        const SizedBox(width: 6),
                        TextButton(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => BookTimetableScreen(
                                  prefilledRoomCode: r.roomCode,
                                  prefilledDate: _selectedDate,
                                  prefilledFromHour: _fromHour,
                                  prefilledToHour: _toHour,
                                ),
                              ),
                            );
                          },
                          child: const Text('Request'),
                        ),
                      ],
                      if (canAllot) ...[
                        const SizedBox(width: 4),
                        FilledButton.tonal(
                          onPressed: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => DirectAllotScreen(
                                  prefilledRoomCode: r.roomCode,
                                  prefilledDate: _selectedDate,
                                  prefilledFromHour: _fromHour,
                                  prefilledToHour: _toHour,
                                ),
                              ),
                            );
                          },
                          child: const Text('Allot now'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
