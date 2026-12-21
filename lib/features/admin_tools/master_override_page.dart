import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/session_provider.dart';
import '../rooms/api/find_appropriate_rooms.dart';
import '../rooms/api/rooms_with_date_and_building.dart';
import 'api/master_override_api.dart';

/// Option 10: Master Override Page (strictly within the 7-day IST window).
class MasterOverridePage extends ConsumerStatefulWidget {
  const MasterOverridePage({super.key});

  @override
  ConsumerState<MasterOverridePage> createState() => _MasterOverridePageState();
}

class _MasterOverridePageState extends ConsumerState<MasterOverridePage> {
  // 0 = Single Room, 1 = Whole Floor, 2 = Multiple Rooms
  int _targetMode = 0;

  List<OverrideRoomOption> _allRooms = [];
  List<MasterOverrideRecord> _activeOverrides = [];

  String _selectedBuilding = 'CRC';
  String? _selectedRoomId;
  int _selectedFloor = 0;
  final Set<String> _multiRoomIds = {};

  late DateTime _startDate;
  late DateTime _endDate;
  int _fromMinutes = 9 * 60;
  int _toMinutes = 12 * 60;

  final _reasonCtrl = TextEditingController();

  OverrideImpactPreview? _preview;
  bool _loading = true;
  bool _previewing = false;
  bool _applying = false;
  String? _error;

  static final List<int> _fromSlots = [
    for (int m = 0; m < 1440; m += 30) m,
  ];

  @override
  void initState() {
    super.initState();
    final today = currentIstDate();
    _startDate = today;
    _endDate = today;
    _loadInitial();
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadInitial() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await Future.wait<dynamic>(<Future<dynamic>>[
        MasterOverrideApi.fetchRooms(),
        MasterOverrideApi.fetchActiveOverrides(),
      ]);
      if (!mounted) return;
      final rooms = res[0] as List<OverrideRoomOption>;
      final overrides = res[1] as List<MasterOverrideRecord>;
      final buildings = rooms.map((r) => r.building).toSet().toList()..sort();
      final defaultBuilding =
          buildings.contains('CRC') ? 'CRC' : (buildings.isNotEmpty ? buildings.first : 'CRC');
      final bRooms = rooms.where((r) => r.building == defaultBuilding).toList();

      setState(() {
        _allRooms = rooms;
        _activeOverrides = overrides;
        _selectedBuilding = defaultBuilding;
        _selectedRoomId = bRooms.isNotEmpty ? bRooms.first.id : null;
        _selectedFloor = bRooms.isNotEmpty ? bRooms.first.floorNumber : 0;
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

  List<String> _resolvedRoomIds() {
    final bRooms =
        _allRooms.where((r) => r.building == _selectedBuilding).toList();
    if (_targetMode == 0) {
      return _selectedRoomId != null ? [_selectedRoomId!] : const [];
    }
    if (_targetMode == 1) {
      return bRooms
          .where((r) => r.floorNumber == _selectedFloor)
          .map((r) => r.id)
          .toList();
    }
    return _multiRoomIds.toList();
  }

  Future<void> _pickDate({required bool isStart}) async {
    final today = currentIstDate();
    final maxDate = today.add(const Duration(days: 6));
    final initial = isStart ? _startDate : _endDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: maxDate,
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        if (_endDate.isBefore(_startDate)) _endDate = _startDate;
      } else {
        _endDate = picked;
        if (_endDate.isBefore(_startDate)) _startDate = _endDate;
      }
      _preview = null;
    });
  }

  Future<void> _runPreview() async {
    setState(() {
      _previewing = true;
      _error = null;
      _preview = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final data = await MasterOverrideApi.previewOverrideImpact(
        session: session,
        roomIds: _resolvedRoomIds(),
        startDate: _startDate,
        endDate: _endDate,
        fromMinutes: _fromMinutes,
        toMinutes: _toMinutes,
      );
      if (!mounted) return;
      setState(() {
        _preview = data;
        _previewing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _previewing = false;
      });
    }
  }

  Future<void> _confirmAndApply() async {
    final reason = _reasonCtrl.text.trim();
    if (reason.isEmpty) {
      setState(() => _error = 'Please enter a reason for the Master Override.');
      return;
    }
    final roomIds = _resolvedRoomIds();
    if (roomIds.isEmpty) {
      setState(() => _error = 'Select at least one room or floor.');
      return;
    }

    // Ensure preview is up to date before confirming
    if (_preview == null) {
      await _runPreview();
      if (_preview == null) return;
    }

    if (!mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('Apply Master Override?'),
          ],
        ),
        content: Text(
          '${roomIds.length} room(s) will be blocked.\n'
          '${_preview!.cancelledClassCount} class(es) will be cancelled.\n'
          '${_preview!.uniquePersonCount} unique person(s) will be notified.\n\n'
          'Reason: $reason',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Block Slot & Notify'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() {
      _applying = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final result = await MasterOverrideApi.applyOverride(
        session: session,
        roomIds: roomIds,
        startDate: _startDate,
        endDate: _endDate,
        fromMinutes: _fromMinutes,
        toMinutes: _toMinutes,
        reason: reason,
      );
      if (!mounted) return;
      _reasonCtrl.clear();
      setState(() {
        _preview = null;
        _applying = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Override applied. Cancelled ${result.cancelledClassCount} class(es), '
            'notified ${result.uniquePersonCount} person(s).',
          ),
        ),
      );
      await _loadInitial();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _applying = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final buildings = _allRooms.map((r) => r.building).toSet().toList()..sort();
    final bRooms =
        _allRooms.where((r) => r.building == _selectedBuilding).toList();
    final floors = bRooms.map((r) => r.floorNumber).toSet().toList()..sort();
    final toSlots = [
      for (int m = _fromMinutes + 30; m <= 1440; m += 30) m,
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Master Override'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _loadInitial,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        DropdownButtonFormField<String>(
                          value: buildings.contains(_selectedBuilding)
                              ? _selectedBuilding
                              : null,
                          decoration: const InputDecoration(
                            labelText: 'Building',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            for (final b in buildings)
                              DropdownMenuItem(value: b, child: Text(b)),
                          ],
                          onChanged: (v) {
                            if (v == null) return;
                            final nextRooms =
                                _allRooms.where((r) => r.building == v).toList();
                            setState(() {
                              _selectedBuilding = v;
                              _selectedRoomId =
                                  nextRooms.isNotEmpty ? nextRooms.first.id : null;
                              _selectedFloor = nextRooms.isNotEmpty
                                  ? nextRooms.first.floorNumber
                                  : 0;
                              _multiRoomIds.clear();
                              _preview = null;
                            });
                          },
                        ),
                        const SizedBox(height: 12),
                        SegmentedButton<int>(
                          showSelectedIcon: false,
                          segments: const [
                            ButtonSegment(value: 0, label: Text('One Room')),
                            ButtonSegment(value: 1, label: Text('Floor')),
                            ButtonSegment(value: 2, label: Text('Multi')),
                          ],
                          selected: {_targetMode},
                          onSelectionChanged: (v) => setState(() {
                            _targetMode = v.first;
                            _preview = null;
                          }),
                        ),
                        const SizedBox(height: 12),
                        if (_targetMode == 0)
                          DropdownButtonFormField<String>(
                            value: bRooms.any((r) => r.id == _selectedRoomId)
                                ? _selectedRoomId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Room',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final r in bRooms)
                                DropdownMenuItem(
                                  value: r.id,
                                  child: Text('${r.roomCode} (Cap ${r.capacity})'),
                                ),
                            ],
                            onChanged: (v) => setState(() {
                              _selectedRoomId = v;
                              _preview = null;
                            }),
                          )
                        else if (_targetMode == 1)
                          DropdownButtonFormField<int>(
                            value: floors.contains(_selectedFloor)
                                ? _selectedFloor
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Floor (all rooms on floor)',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final f in floors)
                                DropdownMenuItem(
                                  value: f,
                                  child: Text(
                                    'Floor $f (${bRooms.where((r) => r.floorNumber == f).length} rooms)',
                                  ),
                                ),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _selectedFloor = v;
                                  _preview = null;
                                });
                              }
                            },
                          )
                        else
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final r in bRooms)
                                FilterChip(
                                  label: Text(r.roomCode),
                                  selected: _multiRoomIds.contains(r.id),
                                  onSelected: (sel) => setState(() {
                                    if (sel) {
                                      _multiRoomIds.add(r.id);
                                    } else {
                                      _multiRoomIds.remove(r.id);
                                    }
                                    _preview = null;
                                  }),
                                ),
                            ],
                          ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDate(isStart: true),
                                icon: const Icon(Icons.calendar_today, size: 16),
                                label: Text(
                                  'From: ${DateFormat('d MMM').format(_startDate)}',
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => _pickDate(isStart: false),
                                icon: const Icon(Icons.calendar_today, size: 16),
                                label: Text(
                                  'To: ${DateFormat('d MMM').format(_endDate)}',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: _fromMinutes,
                                decoration: const InputDecoration(
                                  labelText: 'From Time',
                                  border: OutlineInputBorder(),
                                ),
                                items: [
                                  for (final m in _fromSlots)
                                    DropdownMenuItem(
                                      value: m,
                                      child: Text(formatMinutesHm(m)),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _fromMinutes = v;
                                      if (_toMinutes <= _fromMinutes) {
                                        _toMinutes =
                                            (_fromMinutes + 60).clamp(30, 1440);
                                      }
                                      _preview = null;
                                    });
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<int>(
                                value: toSlots.contains(_toMinutes)
                                    ? _toMinutes
                                    : toSlots.first,
                                decoration: const InputDecoration(
                                  labelText: 'To Time',
                                  border: OutlineInputBorder(),
                                ),
                                items: [
                                  for (final m in toSlots)
                                    DropdownMenuItem(
                                      value: m,
                                      child: Text(formatMinutesHm(m)),
                                    ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() {
                                      _toMinutes = v;
                                      _preview = null;
                                    });
                                  }
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _reasonCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Reason *',
                            hintText: 'e.g. End-Sem Exam / Institute Event',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: _previewing || _applying ? null : _runPreview,
                          icon: const Icon(Icons.preview_outlined),
                          label: Text(
                            _previewing
                                ? 'Checking impact...'
                                : 'Preview Affected Classes',
                          ),
                        ),
                        if (_preview != null) ...[
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.orange.shade300),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${_preview!.cancelledClassCount} class(es) will be cancelled, '
                                  '${_preview!.uniquePersonCount} person(s) will be notified.',
                                  style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Colors.orange.shade900,
                                  ),
                                ),
                                if (_preview!.affectedSlots.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  for (final s in _preview!.affectedSlots.take(10))
                                    Text(
                                      '• ${s.roomLabel} · ${s.slotDate} ${s.timeRange} · ${s.subject}',
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  if (_preview!.affectedSlots.length > 10)
                                    Text(
                                      '... and ${_preview!.affectedSlots.length - 10} more.',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                ],
                              ],
                            ),
                          ),
                        ],
                        if (_error != null) ...[
                          const SizedBox(height: 10),
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.red,
                          ),
                          onPressed: _applying ? null : _confirmAndApply,
                          icon: const Icon(Icons.block_rounded),
                          label: Text(
                            _applying ? 'Applying...' : 'Block Slot & Notify',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                Text(
                  'Active / Upcoming Overrides (${_activeOverrides.length})',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (_activeOverrides.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('No active master overrides.'),
                    ),
                  )
                else
                  for (final ov in _activeOverrides)
                    Card(
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: const Icon(Icons.block, color: Colors.red),
                        title: Text('${ov.roomLabel} · ${ov.reason}'),
                        subtitle: Text(
                          ov.startDate == ov.endDate
                              ? '${ov.startDate} · ${ov.timeRange}'
                              : '${ov.startDate} to ${ov.endDate} · ${ov.timeRange}',
                        ),
                      ),
                    ),
              ],
            ),
    );
  }
}
