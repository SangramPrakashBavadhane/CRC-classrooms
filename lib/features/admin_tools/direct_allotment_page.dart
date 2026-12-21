import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/session_provider.dart';
import '../../models/room.dart';
import '../auth/api/position_request_api.dart';
import '../requests/api/request_api.dart';
import '../rooms/api/find_appropriate_rooms.dart';
import '../rooms/api/rooms_with_date_and_building.dart';
import 'api/direct_allotment_api.dart';

/// Option 9: Direct Allotment Page (Admin immediately allots Single or Weekly slots).
class DirectAllotmentPage extends ConsumerStatefulWidget {
  final String? prefilledBuilding;
  final String? prefilledRoomCode;
  final DateTime? prefilledDate;
  final int? prefilledFromMinutes;
  final int? prefilledToMinutes;

  const DirectAllotmentPage({
    super.key,
    this.prefilledBuilding,
    this.prefilledRoomCode,
    this.prefilledDate,
    this.prefilledFromMinutes,
    this.prefilledToMinutes,
  });

  @override
  ConsumerState<DirectAllotmentPage> createState() =>
      _DirectAllotmentPageState();
}

class _DirectAllotmentPageState extends ConsumerState<DirectAllotmentPage> {
  int _mode = 0; // 0 = Single Slot, 1 = Weekly Allotment

  RequestFormLookups? _lookups;
  String _selectedBuilding = 'CRC';
  String? _selectedRoomId;
  String? _selectedSectionId;

  // Single mode state
  late DateTime _targetDate;
  late int _fromMinutes;
  late int _toMinutes;

  // Weekly mode state
  int _dayOfWeek = 1;
  int _fromHour = 9;
  int _toHour = 10;

  final _purposeCtrl = TextEditingController();
  final List<PersonOption> _selectedIncharges = [];
  String? _pickerPersonId;

  bool _loading = true;
  bool _submitting = false;
  String? _error;

  static const List<String> _days = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static final List<int> _fromSlots = [
    for (int m = 0; m < 1440; m += 30) m,
  ];

  @override
  void initState() {
    super.initState();
    final nowIst = currentIstNow();
    final snappedMin = nowIst.minute >= 30 ? 30 : 0;

    _targetDate = widget.prefilledDate ?? currentIstDate();
    _fromMinutes =
        widget.prefilledFromMinutes ?? (nowIst.hour * 60 + snappedMin);
    _toMinutes =
        widget.prefilledToMinutes ?? (_fromMinutes + 60).clamp(30, 1440);
    if (widget.prefilledBuilding != null && widget.prefilledBuilding != '-') {
      _selectedBuilding = widget.prefilledBuilding!;
    }

    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final session = ref.read(sessionProvider);
      final data = await DirectAllotmentApi.fetchLookups(session);
      if (!mounted) return;

      Room? matchedRoom;
      if (widget.prefilledRoomCode != null) {
        for (final r in data.activeRooms) {
          if (r.roomCode == widget.prefilledRoomCode &&
              r.building == _selectedBuilding) {
            matchedRoom = r;
            break;
          }
        }
      }
      final buildingRooms = data.activeRooms
          .where((r) => r.building == _selectedBuilding)
          .toList();
      matchedRoom ??= buildingRooms.isNotEmpty
          ? buildingRooms.first
          : (data.activeRooms.isNotEmpty ? data.activeRooms.first : null);

      // Pre-select current user as in-charge if logged in with a real person row
      final initialIncharges = <PersonOption>[];
      if (session.personId != 'guest' && session.personId.isNotEmpty) {
        for (final p in data.persons) {
          if (p.id == session.personId) {
            initialIncharges.add(p);
            break;
          }
        }
      }

      setState(() {
        _lookups = data;
        _selectedBuilding = matchedRoom?.building ?? _selectedBuilding;
        _selectedRoomId = matchedRoom?.id;
        _selectedIncharges
          ..clear()
          ..addAll(initialIncharges);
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

  @override
  void dispose() {
    _purposeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final today = currentIstDate();
    final picked = await showDatePicker(
      context: context,
      initialDate: _targetDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 6)),
    );
    if (picked != null) setState(() => _targetDate = picked);
  }

  Future<void> _submit(SessionState session) async {
    if (_selectedRoomId == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final inchargeIds = _selectedIncharges.map((p) => p.id).toList();
      if (_mode == 0) {
        await DirectAllotmentApi.allotSingle(
          session: session,
          roomId: _selectedRoomId!,
          targetDate: _targetDate,
          fromMinutes: _fromMinutes,
          toMinutes: _toMinutes,
          purpose: _purposeCtrl.text,
          sectionId: _selectedSectionId,
          inchargeIds: inchargeIds,
        );
      } else {
        await DirectAllotmentApi.allotWeekly(
          session: session,
          roomId: _selectedRoomId!,
          sectionId: _selectedSectionId ?? '',
          dayOfWeek: _dayOfWeek,
          fromHour: _fromHour,
          toHour: _toHour,
          courseOrSubject: _purposeCtrl.text,
          inchargeIds: inchargeIds,
        );
      }

      if (!mounted) return;
      _purposeCtrl.clear();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _mode == 0
                ? 'Room allotted directly & recorded in audit log.'
                : 'Weekly allotment saved (starts on Day +7 rollover) & logged.',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final rooms = _lookups?.activeRooms ?? const <Room>[];
    final buildings = rooms.map((r) => r.building).toSet().toList()..sort();
    final buildingRooms =
        rooms.where((r) => r.building == _selectedBuilding).toList();
    final sections = _lookups?.sections ?? const <SectionOption>[];
    final availablePersons = (_lookups?.persons ?? const <PersonOption>[])
        .where((p) => !_selectedIncharges.any((sel) => sel.id == p.id))
        .toList();

    final toSlots = [
      for (int m = _fromMinutes + 30; m <= 1440; m += 30) m,
    ];
    final toHours = [for (int h = _fromHour + 1; h <= 22; h++) h];

    return Scaffold(
      appBar: AppBar(title: const Text('Direct Allotment')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Single Slot')),
                    ButtonSegment(value: 1, label: Text('Weekly Allotment')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (v) {
                    setState(() {
                      _mode = v.first;
                      _error = null;
                      if (_mode == 1 &&
                          (_selectedSectionId == null ||
                              _selectedSectionId!.isEmpty) &&
                          sections.isNotEmpty) {
                        _selectedSectionId = sections.first.id;
                      }
                    });
                  },
                ),
                const SizedBox(height: 14),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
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
                                  final nextRooms = rooms
                                      .where((r) => r.building == v)
                                      .toList();
                                  setState(() {
                                    _selectedBuilding = v;
                                    _selectedRoomId = nextRooms.isNotEmpty
                                        ? nextRooms.first.id
                                        : null;
                                  });
                                },
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: buildingRooms
                                        .any((r) => r.id == _selectedRoomId)
                                    ? _selectedRoomId
                                    : null,
                                decoration: const InputDecoration(
                                  labelText: 'Room',
                                  border: OutlineInputBorder(),
                                ),
                                items: [
                                  for (final r in buildingRooms)
                                    DropdownMenuItem(
                                      value: r.id,
                                      child: Text('${r.roomCode} (${r.capacity})'),
                                    ),
                                ],
                                onChanged: (v) =>
                                    setState(() => _selectedRoomId = v),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (_mode == 0) ...[
                          OutlinedButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.calendar_today, size: 18),
                            label: Text(
                              'Date: ${DateFormat('EEE, d MMM yyyy').format(_targetDate)}',
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: _fromMinutes,
                                  decoration: const InputDecoration(
                                    labelText: 'From (:00 / :30)',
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
                                          _toMinutes = (_fromMinutes + 60)
                                              .clamp(30, 1440);
                                        }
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
                                    labelText: 'To (:00 / :30)',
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
                                      setState(() => _toMinutes = v);
                                    }
                                  },
                                ),
                              ),
                            ],
                          ),
                        ] else ...[
                          DropdownButtonFormField<int>(
                            value: _dayOfWeek,
                            decoration: const InputDecoration(
                              labelText: 'Day of Week (1–7)',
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
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: _fromHour,
                                  decoration: const InputDecoration(
                                    labelText: 'From (full hour)',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: [
                                    for (int h = 8; h <= 21; h++)
                                      DropdownMenuItem(
                                        value: h,
                                        child: Text(
                                          '${h.toString().padLeft(2, '0')}:00',
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) {
                                      setState(() {
                                        _fromHour = v;
                                        if (_toHour <= _fromHour) {
                                          _toHour = _fromHour + 1;
                                        }
                                      });
                                    }
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: toHours.contains(_toHour)
                                      ? _toHour
                                      : toHours.first,
                                  decoration: const InputDecoration(
                                    labelText: 'To (full hour)',
                                    border: OutlineInputBorder(),
                                  ),
                                  items: [
                                    for (final h in toHours)
                                      DropdownMenuItem(
                                        value: h,
                                        child: Text(
                                          '${h.toString().padLeft(2, '0')}:00',
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) {
                                    if (v != null) setState(() => _toHour = v);
                                  },
                                ),
                              ),
                            ],
                          ),
                        ],
                        const SizedBox(height: 12),
                        if (_mode == 0)
                          DropdownButtonFormField<String?>(
                            value: _selectedSectionId,
                            decoration: const InputDecoration(
                              labelText: 'Section (optional)',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              const DropdownMenuItem<String?>(
                                value: null,
                                child: Text('None / General Event'),
                              ),
                              for (final s in sections)
                                DropdownMenuItem<String?>(
                                  value: s.id,
                                  child: Text(s.label),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _selectedSectionId = v),
                          )
                        else
                          DropdownButtonFormField<String>(
                            value: sections.any((s) => s.id == _selectedSectionId)
                                ? _selectedSectionId
                                : null,
                            decoration: const InputDecoration(
                              labelText: 'Section *',
                              border: OutlineInputBorder(),
                            ),
                            items: [
                              for (final s in sections)
                                DropdownMenuItem(
                                  value: s.id,
                                  child: Text(s.label),
                                ),
                            ],
                            onChanged: (v) =>
                                setState(() => _selectedSectionId = v),
                          ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _purposeCtrl,
                          decoration: InputDecoration(
                            labelText: _mode == 0
                                ? 'Purpose / Subject *'
                                : 'Course / Subject *',
                            hintText: _mode == 0
                                ? 'e.g. Guest Seminar / Extra Lecture'
                                : 'e.g. Computer Networks',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'In-charge Person(s) *',
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: 6),
                        if (_selectedIncharges.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Text(
                              'Pick at least one in-charge person below.',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.orange.shade800,
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              for (final p in _selectedIncharges)
                                Chip(
                                  label: Text(p.fullName),
                                  onDeleted: () => setState(
                                    () => _selectedIncharges.remove(p),
                                  ),
                                ),
                            ],
                          ),
                        const SizedBox(height: 8),
                        if (availablePersons.isNotEmpty)
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: availablePersons
                                          .any((p) => p.id == _pickerPersonId)
                                      ? _pickerPersonId
                                      : null,
                                  decoration: const InputDecoration(
                                    labelText: 'Add in-charge person',
                                    border: OutlineInputBorder(),
                                    isDense: true,
                                  ),
                                  items: [
                                    for (final p in availablePersons)
                                      DropdownMenuItem(
                                        value: p.id,
                                        child: Text(p.fullName),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _pickerPersonId = v),
                                ),
                              ),
                              const SizedBox(width: 8),
                              OutlinedButton(
                                onPressed: () {
                                  if (_pickerPersonId == null) return;
                                  final match = availablePersons.firstWhere(
                                    (p) => p.id == _pickerPersonId,
                                  );
                                  setState(() {
                                    _selectedIncharges.add(match);
                                    _pickerPersonId = null;
                                  });
                                },
                                child: const Text('Add'),
                              ),
                            ],
                          ),
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Text(
                              _error!,
                              style: TextStyle(color: Colors.red.shade800),
                            ),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton.icon(
                          onPressed:
                              _submitting ? null : () => _submit(session),
                          icon: const Icon(Icons.bolt_rounded),
                          label: Text(
                            _submitting
                                ? 'Allotting...'
                                : _mode == 0
                                    ? 'Allot Single Slot Now'
                                    : 'Allot Weekly Class Now',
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
