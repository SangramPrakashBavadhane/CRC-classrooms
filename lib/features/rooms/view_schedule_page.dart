import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../core/app_theme.dart';
import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../admin_tools/api/room_maintenance_api.dart';
import 'api/find_appropriate_rooms.dart';
import 'api/rooms_with_date_and_building.dart';

enum _CellStatus { free, occupied, blocked, maintenance }

/// View Schedule (Power 1):
/// X-axis shows 10 full-hour columns (08:00..17:00), and each 1-hour box
/// splits into two 30-min halves (:00-:30 and :30-:00) so half-hour slots
/// color only their half of the hour box.
class ViewSchedulePage extends ConsumerStatefulWidget {
  const ViewSchedulePage({super.key});

  @override
  ConsumerState<ViewSchedulePage> createState() => _ViewSchedulePageState();
}

class _ViewSchedulePageState extends ConsumerState<ViewSchedulePage> {
  static const List<int> _hours = [8, 9, 10, 11, 12, 13, 14, 15, 16, 17];
  static const double _rowHeight = 40;
  static const double _cellWidth = 64;

  late DateTime _selectedDate;
  String _selectedBuilding = 'CRC';
  int? _selectedFloor; // null = All floors

  ViewScheduleResult? _result;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _selectedDate = currentIstDate();
    _fetchSchedule();
  }

  Future<void> _fetchSchedule() async {
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final session = ref.read(sessionProvider);
      final data = await RoomsWithDateAndBuildingApi.fetch(
        session: session,
        date: _selectedDate,
        building: _selectedBuilding,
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
      _fetchSchedule();
    }
  }

  /// Checks one 30-minute half [halfStartMin, halfStartMin + 30).
  (_CellStatus, ScheduleTimeSlot?) _halfStatusFor(
    ClassroomSchedule room,
    int halfStartMin,
  ) {
    if (!room.isActivePermanent) {
      return (_CellStatus.maintenance, null);
    }

    final halfEndMin = halfStartMin + 30;
    for (final s in room.timeslots) {
      if (s.startMinutes < halfEndMin && s.endMinutes > halfStartMin) {
        return (
          s.slotType == 'BLOCKED' ? _CellStatus.blocked : _CellStatus.occupied,
          s,
        );
      }
    }

    return (_CellStatus.free, null);
  }

  void _showHalfInfo(
    ClassroomSchedule room,
    int halfStartMin,
    _CellStatus status,
    ScheduleTimeSlot? slot,
  ) {
    final session = ref.read(sessionProvider);
    if (slot != null &&
        (status == _CellStatus.occupied || status == _CellStatus.blocked) &&
        session.hasPower(AppPowers.viewSlotDetails)) {
      _openSlotDetailsDialog(room, slot, session);
      return;
    }

    final window =
        '${formatMinutesHm(halfStartMin)}–${formatMinutesHm(halfStartMin + 30)}';
    final msg = switch (status) {
      _CellStatus.free =>
        '${room.building} ${room.roomCode} ($window): Free (Cap ${room.capacity})',
      _CellStatus.occupied =>
        '${room.building} ${room.roomCode} (${slot!.startTime}–${slot.endTime}): Occupied (${slot.sourceType})',
      _CellStatus.blocked =>
        '${room.building} ${room.roomCode} (${slot!.startTime}–${slot.endTime}): Blocked (Override)',
      _CellStatus.maintenance =>
        '${room.building} ${room.roomCode}: Under Maintenance'
        '${room.maintenanceNote != null ? ' (${room.maintenanceNote})' : ''}',
    };

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _openSlotDetailsDialog(
    ClassroomSchedule room,
    ScheduleTimeSlot slot,
    SessionState session,
  ) async {
    final canAdminCancel = session.hasPower(AppPowers.roomMaintenance);
    final roomLabel = '${room.building} ${room.roomCode}';

    await showDialog<void>(
      context: context,
      builder: (ctx) => FutureBuilder<SlotDetails>(
        future: RoomsWithDateAndBuildingApi.fetchSlotDetails(
          session: session,
          slotId: slot.slotId,
        ),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const AlertDialog(
              content: SizedBox(
                height: 72,
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          if (snapshot.hasError) {
            return AlertDialog(
              title: Text(roomLabel),
              content: Text(
                snapshot.error.toString().replaceFirst('Exception: ', ''),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('Close'),
                ),
              ],
            );
          }

          final d = snapshot.data!;
          return AlertDialog(
            title: Text('$roomLabel · ${d.sourceType}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  d.courseOrPurpose,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                Text('Date: ${d.slotDate}'),
                Text('Time: ${d.timeRange}'),
                Text('Section: ${d.sectionLabel}'),
                Text('In-charge: ${d.inchargeNames}'),
                Text('Organizer: ${d.organizerName}'),
              ],
            ),
            actions: [
              if (canAdminCancel)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: Colors.red),
                  onPressed: () async {
                    Navigator.of(ctx).pop();
                    try {
                      await RoomMaintenanceApi.cancelScheduledSlot(
                        session: session,
                        slotId: d.slotId,
                        roomLabel: roomLabel,
                        timeRange: d.timeRange,
                      );
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Cancelled slot in $roomLabel (${d.timeRange}).',
                          ),
                        ),
                      );
                      _fetchSchedule();
                    } catch (e) {
                      if (!mounted) return;
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            e.toString().replaceFirst('Exception: ', ''),
                          ),
                        ),
                      );
                    }
                  },
                  child: const Text('Cancel Slot'),
                ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('Close'),
              ),
            ],
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dbBuildings = _result?.buildings ?? ['CRC'];
    final buildingChoices = [...dbBuildings, 'All'];
    final today = currentIstDate();
    final classrooms = (_result?.classrooms ?? const <ClassroomSchedule>[])
        .where((r) => _selectedFloor == null || r.floorNumber == _selectedFloor)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('View Schedule'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _fetchSchedule,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Column(
        children: [
          // Top Bar: Building + Date Selector
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: DropdownButtonFormField<String>(
                        value: buildingChoices.contains(_selectedBuilding)
                            ? _selectedBuilding
                            : 'CRC',
                        decoration: const InputDecoration(
                          labelText: 'Building',
                          border: OutlineInputBorder(),
                          isDense: true,
                        ),
                        items: [
                          for (final b in buildingChoices)
                            DropdownMenuItem(
                              value: b,
                              child: Text(b == 'All' ? 'All Buildings' : b),
                            ),
                        ],
                        onChanged: (val) {
                          if (val != null && val != _selectedBuilding) {
                            setState(() => _selectedBuilding = val);
                            _fetchSchedule();
                          }
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 3,
                      child: OutlinedButton.icon(
                        onPressed: _pickDate,
                        icon: const Icon(Icons.calendar_today, size: 18),
                        label: Text(
                          DateFormat('EEE, d MMM').format(_selectedDate),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (int offset = 0; offset < 7; offset++)
                        Builder(
                          builder: (_) {
                            final d = today.add(Duration(days: offset));
                            final isSelected = d == _selectedDate;
                            final label = offset == 0
                                ? 'Today'
                                : DateFormat('EEE d').format(d);
                            return Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: isSelected,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) {
                                  if (!isSelected) {
                                    setState(() => _selectedDate = d);
                                    _fetchSchedule();
                                  }
                                },
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      ChoiceChip(
                        label: const Text('All Floors'),
                        selected: _selectedFloor == null,
                        visualDensity: VisualDensity.compact,
                        onSelected: (_) => setState(() => _selectedFloor = null),
                      ),
                      const SizedBox(width: 6),
                      for (int f = 0; f <= 6; f++) ...[
                        ChoiceChip(
                          label: Text('F$f'),
                          selected: _selectedFloor == f,
                          visualDensity: VisualDensity.compact,
                          onSelected: (_) => setState(() => _selectedFloor = f),
                        ),
                        const SizedBox(width: 6),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 8),
                const Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    _LegendItem(color: AppTheme.statusFree, label: 'Free'),
                    _LegendItem(color: AppTheme.statusOccupied, label: 'Occupied'),
                    _LegendItem(color: AppTheme.statusBlocked, label: 'Blocked'),
                    _LegendItem(
                      color: AppTheme.statusMaintenance,
                      label: 'Maintenance',
                    ),
                  ],
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // Schedule Matrix (Y-axis: Classrooms, X-axis: 1-hour split boxes)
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
                                onPressed: _fetchSchedule,
                                child: const Text('Retry'),
                              ),
                            ],
                          ),
                        ),
                      )
                    : classrooms.isEmpty
                        ? const Center(child: Text('No classrooms found.'))
                        : _buildMatrixGrid(classrooms),
          ),
        ],
      ),
    );
  }

  Widget _buildMatrixGrid(List<ClassroomSchedule> classrooms) {
    final showBuildingPrefix = _selectedBuilding == 'All';
    final leftColWidth = showBuildingPrefix ? 92.0 : 72.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Fixed Y-axis column: Room codes
          Column(
            children: [
              Container(
                width: leftColWidth,
                height: 36,
                alignment: Alignment.centerLeft,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: const Text(
                  'Room',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              for (final room in classrooms)
                Container(
                  width: leftColWidth,
                  height: _rowHeight,
                  alignment: Alignment.centerLeft,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                    showBuildingPrefix
                        ? '${room.building} ${room.roomCode}'
                        : room.roomCode,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
            ],
          ),

          // Horizontally scrollable X-axis: 1-hour boxes 08:00..17:00
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      for (final h in _hours)
                        Container(
                          width: _cellWidth,
                          height: 36,
                          alignment: Alignment.center,
                          child: Text(
                            '${h.toString().padLeft(2, '0')}:00',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 12,
                            ),
                          ),
                        ),
                    ],
                  ),
                  for (final room in classrooms)
                    Row(
                      children: [
                        for (final h in _hours)
                          Builder(
                            builder: (_) {
                              final firstMin = h * 60;
                              final secondMin = firstMin + 30;
                              final (st1, slot1) = _halfStatusFor(room, firstMin);
                              final (st2, slot2) =
                                  _halfStatusFor(room, secondMin);

                              return _HourSplitCell(
                                width: _cellWidth,
                                height: _rowHeight,
                                leftStatus: st1,
                                rightStatus: st2,
                                leftLive: slot1?.isLive ?? false,
                                rightLive: slot2?.isLive ?? false,
                                onTapLeft: () =>
                                    _showHalfInfo(room, firstMin, st1, slot1),
                                onTapRight: () =>
                                    _showHalfInfo(room, secondMin, st2, slot2),
                              );
                            },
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

/// 1-hour cell split into left (:00-:30) and right (:30-:00) color halves.
class _HourSplitCell extends StatelessWidget {
  final double width;
  final double height;
  final _CellStatus leftStatus;
  final _CellStatus rightStatus;
  final bool leftLive;
  final bool rightLive;
  final VoidCallback onTapLeft;
  final VoidCallback onTapRight;

  const _HourSplitCell({
    required this.width,
    required this.height,
    required this.leftStatus,
    required this.rightStatus,
    required this.leftLive,
    required this.rightLive,
    required this.onTapLeft,
    required this.onTapRight,
  });

  Color _colorFor(_CellStatus s) => switch (s) {
        _CellStatus.free => AppTheme.statusFree,
        _CellStatus.occupied => AppTheme.statusOccupied,
        _CellStatus.blocked => AppTheme.statusBlocked,
        _CellStatus.maintenance => AppTheme.statusMaintenance,
      };

  String _fullLabel(_CellStatus s, bool live) => switch (s) {
        _CellStatus.free => 'Free',
        _CellStatus.occupied => live ? 'LIVE' : 'Busy',
        _CellStatus.blocked => 'Blocked',
        _CellStatus.maintenance => 'Maint',
      };

  String _shortLabel(_CellStatus s, bool live) => switch (s) {
        _CellStatus.free => 'F',
        _CellStatus.occupied => live ? 'L' : 'B',
        _CellStatus.blocked => 'X',
        _CellStatus.maintenance => 'M',
      };

  @override
  Widget build(BuildContext context) {
    final isSame = leftStatus == rightStatus && leftLive == rightLive;

    if (isSame) {
      return GestureDetector(
        onTap: onTapLeft,
        child: Container(
          width: width - 4,
          height: height - 6,
          margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: _colorFor(leftStatus),
            borderRadius: BorderRadius.circular(6),
            border: leftLive
                ? Border.all(color: Colors.redAccent, width: 2)
                : null,
          ),
          child: Text(
            _fullLabel(leftStatus, leftLive),
            style: const TextStyle(
              color: Colors.white,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      );
    }

    // Different halves: draw left (:00-:30) and right (:30-:00) side by side
    return Container(
      width: width - 4,
      height: height - 6,
      margin: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(6)),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: onTapLeft,
              child: Container(
                height: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _colorFor(leftStatus),
                  border: leftLive
                      ? Border.all(color: Colors.redAccent, width: 2)
                      : null,
                ),
                child: Text(
                  _shortLabel(leftStatus, leftLive),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: onTapRight,
              child: Container(
                height: double.infinity,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: _colorFor(rightStatus),
                  border: rightLive
                      ? Border.all(color: Colors.redAccent, width: 2)
                      : null,
                ),
                child: Text(
                  _shortLabel(rightStatus, rightLive),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final Color color;
  final String label;

  const _LegendItem({required this.color, required this.label});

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
