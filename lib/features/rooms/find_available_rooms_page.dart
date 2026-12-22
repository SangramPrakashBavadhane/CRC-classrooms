import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/app_theme.dart';
import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../requests/request_single_slot_page.dart';
import 'api/find_appropriate_rooms.dart';
import 'api/rooms_with_date_and_building.dart';

/// Find Available Rooms (Power 2):
/// Defaults on first open: Capacity 50, Today (IST), Current 30-min slot (+1h), CRC, Floor 1.
/// All time selections are strictly in 30-minute (half or full hour) steps.
/// Option '-' on Building, Floor, or Capacity means "all / ignore this filter".
class FindAvailableRoomsPage extends ConsumerStatefulWidget {
  const FindAvailableRoomsPage({super.key});

  @override
  ConsumerState<FindAvailableRoomsPage> createState() =>
      _FindAvailableRoomsPageState();
}

class _FindAvailableRoomsPageState
    extends ConsumerState<FindAvailableRoomsPage> {
  late DateTime _selectedDate;
  late int _fromMinutes; // 0..1410 in 30-min steps
  late int _toMinutes; // 30..1440 in 30-min steps
  String _selectedBuilding = 'CRC';
  String _selectedFloor = '1'; // '0'..'6' or '-' for All
  String _selectedCapacity = '50'; // number string or '-' for All

  FindRoomsResult? _result;
  bool _loading = true;
  String? _error;

  static final List<int> _fromSlotOptions = [
    for (int m = 0; m < 1440; m += 30) m,
  ];

  static const List<String> _capacityChoices = [
    '-',
    '20',
    '30',
    '40',
    '50',
    '60',
    '80',
    '100',
    '120',
  ];

  @override
  void initState() {
    super.initState();
    final nowIst = currentIstNow();
    _selectedDate = DateTime(nowIst.year, nowIst.month, nowIst.day);
    // Snap current IST time to nearest lower 30-minute boundary (:00 or :30)
    final snappedMin = nowIst.minute >= 30 ? 30 : 0;
    _fromMinutes = nowIst.hour * 60 + snappedMin;
    _toMinutes = (_fromMinutes + 60).clamp(30, 1440);

    _fetchAvailableRooms();
  }

  Future<void> _fetchAvailableRooms() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = ref.read(sessionProvider);
      final floorInt =
          _selectedFloor == '-' ? null : int.tryParse(_selectedFloor);
      final capInt =
          _selectedCapacity == '-' ? null : int.tryParse(_selectedCapacity);

      final data = await FindAppropriateRoomsApi.fetch(
        session: session,
        date: _selectedDate,
        fromMinutes: _fromMinutes,
        toMinutes: _toMinutes,
        building: _selectedBuilding,
        floor: floorInt,
        minCapacity: capInt,
      );
      if (!mounted) return;
      setState(() {
        _result = data;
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

  Future<void> _pickDate() async {
    final today = currentIstDate();
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 6)),
    );
    if (picked != null && picked != _selectedDate) {
      setState(() => _selectedDate = picked);
      _fetchAvailableRooms();
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final canRequest = session.hasPower(AppPowers.requestSingleSlot);

    final buildings = [...(_result?.buildings ?? ['CRC']), '-'];
    final floorsInBuilding = _result?.floorsInSelectedBuilding ??
        [0, 1, 2, 3, 4, 5, 6];
    final floorChoices = [
      ...floorsInBuilding.map((f) => '$f'),
      '-',
    ];
    final activeFloorValue =
        floorChoices.contains(_selectedFloor) ? _selectedFloor : '-';
    final toSlotOptions = [
      for (int m = _fromMinutes + 30; m <= 1440; m += 30) m,
    ];
    final rooms = _result?.availableRooms ?? const [];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Find Available Rooms'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _fetchAvailableRooms,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Filters Panel (Date, half/full-hour From & To, Building, Floor, Capacity)
          Container(
            color: Colors.white,
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                // Row 1: Date + From (30-min) + To (30-min)
                Row(
                  children: [
                    Expanded(
                      flex: 4,
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 16),
                        label: Text(
                          DateFormat('EEE d MMM').format(_selectedDate),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        value: _fromMinutes,
                        decoration: const InputDecoration(
                          labelText: 'From',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final m in _fromSlotOptions)
                            DropdownMenuItem(
                              value: m,
                              child: Text(formatMinutesHm(m)),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null && val != _fromMinutes) {
                            setState(() {
                              _fromMinutes = val;
                              if (_toMinutes <= _fromMinutes) {
                                _toMinutes = (_fromMinutes + 60).clamp(30, 1440);
                              }
                            });
                            _fetchAvailableRooms();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      flex: 3,
                      child: DropdownButtonFormField<int>(
                        value: toSlotOptions.contains(_toMinutes)
                            ? _toMinutes
                            : toSlotOptions.first,
                        decoration: const InputDecoration(
                          labelText: 'To',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final m in toSlotOptions)
                            DropdownMenuItem(
                              value: m,
                              child: Text(formatMinutesHm(m)),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null && val != _toMinutes) {
                            setState(() => _toMinutes = val);
                            _fetchAvailableRooms();
                          }
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),

                // Row 2: Building + Floor (with '-') + Capacity (with '-')
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: buildings.contains(_selectedBuilding)
                            ? _selectedBuilding
                            : 'CRC',
                        decoration: const InputDecoration(
                          labelText: 'Building',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final b in buildings)
                            DropdownMenuItem(
                              value: b,
                              child: Text(b == '-' ? '- (All)' : b),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null && val != _selectedBuilding) {
                            setState(() {
                              _selectedBuilding = val;
                              _selectedFloor = '-';
                            });
                            _fetchAvailableRooms();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: activeFloorValue,
                        decoration: const InputDecoration(
                          labelText: 'Floor',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final f in floorChoices)
                            DropdownMenuItem(
                              value: f,
                              child: Text(
                                f == '-'
                                    ? '- (All)'
                                    : (f == '0' ? 'G (0)' : 'Floor $f'),
                              ),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null && val != _selectedFloor) {
                            setState(() => _selectedFloor = val);
                            _fetchAvailableRooms();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: _selectedCapacity,
                        decoration: const InputDecoration(
                          labelText: 'Min Cap',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final c in _capacityChoices)
                            DropdownMenuItem(
                              value: c,
                              child: Text(c == '-' ? '- (All)' : '$c+'),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null && val != _selectedCapacity) {
                            setState(() => _selectedCapacity = val);
                            _fetchAvailableRooms();
                          }
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Results Area
          Expanded(
            child: _loading
                ? const Center(child: CircularProgressIndicator())
                : _error != null
                    ? Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(_error!, textAlign: TextAlign.center),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: _fetchAvailableRooms,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          Text(
                            'Available Rooms (${rooms.length}) · '
                            '${formatMinutesHm(_fromMinutes)}–${formatMinutesHm(_toMinutes)}',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          if (rooms.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'No free rooms match these filters. Try floor "-" or another time.',
                                ),
                              ),
                            ),
                          for (final r in rooms)
                            Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                leading: Container(
                                  width: 40,
                                  height: 40,
                                  decoration: BoxDecoration(
                                    color: AppTheme.emeraldBg,
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Icon(
                                    Icons.meeting_room_outlined,
                                    color: AppTheme.emeraldIcon,
                                    size: 20,
                                  ),
                                ),
                                title: Text(
                                  '${r.building} · Room ${r.roomCode}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppTheme.textPrimary,
                                  ),
                                ),
                                subtitle: Text(
                                  '${r.floorNumber == 0 ? 'Ground Floor' : 'Floor ${r.floorNumber}'} · Capacity ${r.capacity}',
                                  style: const TextStyle(
                                    color: AppTheme.textMuted,
                                    fontSize: 12,
                                  ),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: AppTheme.statusFreeBg,
                                        borderRadius: BorderRadius.circular(10),
                                        border: Border.all(
                                          color: AppTheme.emeraldBorder,
                                        ),
                                      ),
                                      child: const Text(
                                        'Free',
                                        style: TextStyle(
                                          color: AppTheme.statusFree,
                                          fontWeight: FontWeight.w700,
                                          fontSize: 11,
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
                                              builder: (_) =>
                                                  RequestSingleSlotPage(
                                                prefilledBuilding: r.building,
                                                prefilledRoomCode: r.roomCode,
                                                prefilledDate: _selectedDate,
                                                prefilledFromMinutes:
                                                    _fromMinutes,
                                                prefilledToMinutes: _toMinutes,
                                              ),
                                            ),
                                          );
                                        },
                                        child: const Text('Request'),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
          ),
        ],
      ),
    );
  }
}
