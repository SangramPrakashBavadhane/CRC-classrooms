import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session_provider.dart';
import '../../models/room.dart';
import '../auth/api/position_request_api.dart';
import 'api/request_api.dart';

/// Option 6: Request Weekly Timetable wired to Supabase `requests_weekly_tt`.
class RequestWeeklyTtPage extends ConsumerStatefulWidget {
  const RequestWeeklyTtPage({super.key});

  @override
  ConsumerState<RequestWeeklyTtPage> createState() =>
      _RequestWeeklyTtPageState();
}

class _RequestWeeklyTtPageState extends ConsumerState<RequestWeeklyTtPage> {
  int _mode = 0; // 0 = Add Timetable, 1 = Remove Existing

  RequestFormLookups? _lookups;
  String? _selectedSectionId;
  int _dayOfWeek = 1;
  int _fromHour = 9;
  int _toHour = 10;
  String _selectedBuilding = 'CRC';
  String? _selectedRoomId;
  String? _pickerPersonId;

  final _subjectCtrl = TextEditingController();
  final List<PersonOption> _extraIncharges = [];
  final List<WeeklySlotDraftInput> _draftList = [];

  List<ApprovedWeeklyItem> _approvedClasses = [];
  bool _loading = true;
  bool _loadingApproved = false;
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

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  Future<void> _loadLookups() async {
    try {
      final session = ref.read(sessionProvider);
      final data = await RequestApi.fetchFormLookups(session);
      if (!mounted) return;

      final defaultSecId = data.lockedCrSectionId ??
          (data.sections.isNotEmpty ? data.sections.first.id : null);
      final crcRooms = data.activeRooms
          .where((r) => r.building == _selectedBuilding)
          .toList();
      final defaultRoom = crcRooms.isNotEmpty
          ? crcRooms.first
          : data.activeRooms.firstOrNull;

      setState(() {
        _lookups = data;
        _selectedSectionId = defaultSecId;
        _selectedBuilding = defaultRoom?.building ?? 'CRC';
        _selectedRoomId = defaultRoom?.id;
        _loading = false;
      });

      if (defaultSecId != null) {
        _loadApprovedForSection(defaultSecId);
      }
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceFirst('Exception: ', '');
        _loading = false;
      });
    }
  }

  Future<void> _loadApprovedForSection(String sectionId) async {
    setState(() => _loadingApproved = true);
    try {
      final items = await RequestApi.fetchApprovedWeeklyForSection(sectionId);
      if (!mounted) return;
      setState(() {
        _approvedClasses = items;
        _loadingApproved = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingApproved = false);
    }
  }

  @override
  void dispose() {
    _subjectCtrl.dispose();
    super.dispose();
  }

  void _addToDraft(SessionState session) {
    if (_subjectCtrl.text.trim().isEmpty || _selectedRoomId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter subject and select room.')),
      );
      return;
    }

    final room = (_lookups?.activeRooms ?? [])
        .firstWhere((r) => r.id == _selectedRoomId);
    final inchargeIds = [
      session.personId,
      ..._extraIncharges.map((e) => e.id),
    ];
    final inchargeNames = [
      session.displayName,
      ..._extraIncharges.map((e) => e.fullName),
    ].join(', ');

    setState(() {
      _draftList.add(
        WeeklySlotDraftInput(
          dayOfWeek: _dayOfWeek,
          fromHour: _fromHour,
          toHour: _toHour,
          roomId: room.id,
          roomLabel: '${room.building} ${room.roomCode}',
          courseOrSubject: _subjectCtrl.text.trim(),
          inchargePersonIds: inchargeIds,
          inchargeNamesLabel: inchargeNames,
        ),
      );
      _subjectCtrl.clear();
    });
  }

  Future<void> _submitDrafts(SessionState session) async {
    if (_selectedSectionId == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });

    try {
      final count = _draftList.length;
      await RequestApi.submitWeeklyTimetable(
        session: session,
        sectionId: _selectedSectionId!,
        slots: _draftList,
      );
      if (!mounted) return;
      setState(() => _draftList.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            count == 1
                ? 'Submitted 1 weekly slot (PENDING Admin approval).'
                : 'Submitted $count grouped slots (PENDING Admin approval).',
          ),
        ),
      );
    } catch (e) {
      setState(() => _error = e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _sendRemoval(
    SessionState session,
    ApprovedWeeklyItem item,
  ) async {
    try {
      await RequestApi.requestWeeklyRemoval(
        session: session,
        weeklyAllotmentId: item.id,
      );
      if (!mounted) return;
      if (_selectedSectionId != null) {
        _loadApprovedForSection(_selectedSectionId!);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Removal request sent to Admin.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);
    final sections = _lookups?.sections ?? const <SectionOption>[];
    final isLocked = _lookups?.lockedCrSectionId != null;
    final rooms = _lookups?.activeRooms ?? const <Room>[];
    final buildings = rooms.map((r) => r.building).toSet().toList()..sort();
    final buildingRooms =
        rooms.where((r) => r.building == _selectedBuilding).toList();
    final otherPersons = (_lookups?.persons ?? const <PersonOption>[])
        .where(
          (p) =>
              p.id != session.personId &&
              !_extraIncharges.any((e) => e.id == p.id),
        )
        .toList();
    final toHours = [for (int h = _fromHour + 1; h <= 22; h++) h];

    String lockedSectionLabel = session.sectionLabel ?? '-';
    if (isLocked) {
      for (final s in sections) {
        if (s.id == _lookups!.lockedCrSectionId) {
          lockedSectionLabel = s.label;
          break;
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Request Weekly Timetable')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                SegmentedButton<int>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: 0, label: Text('Add Timetable')),
                    ButtonSegment(value: 1, label: Text('Remove Existing')),
                  ],
                  selected: {_mode},
                  onSelectionChanged: (v) {
                    setState(() => _mode = v.first);
                    if (v.first == 1 && _selectedSectionId != null) {
                      _loadApprovedForSection(_selectedSectionId!);
                    }
                  },
                ),
                const SizedBox(height: 14),
                if (isLocked)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'Section (auto-filled & locked)',
                        border: OutlineInputBorder(),
                        suffixIcon: Icon(Icons.lock_outline, size: 18),
                      ),
                      child: Text(lockedSectionLabel),
                    ),
                  )
                else
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: DropdownButtonFormField<String>(
                      value: sections.any((s) => s.id == _selectedSectionId)
                          ? _selectedSectionId
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'Section',
                        border: OutlineInputBorder(),
                      ),
                      items: [
                        for (final s in sections)
                          DropdownMenuItem(value: s.id, child: Text(s.label)),
                      ],
                      onChanged: (v) {
                        if (v == null) return;
                        setState(() => _selectedSectionId = v);
                        _loadApprovedForSection(v);
                      },
                    ),
                  ),
                if (_mode == 0) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                          const SizedBox(height: 12),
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
                                        child: Text(
                                          '${r.roomCode} (${r.capacity})',
                                        ),
                                      ),
                                  ],
                                  onChanged: (v) =>
                                      setState(() => _selectedRoomId = v),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _subjectCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Course / Subject *',
                              hintText: 'e.g. Data Structures',
                              border: OutlineInputBorder(),
                            ),
                          ),
                          const SizedBox(height: 14),
                          Text(
                            'In-charge Person(s)',
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              Chip(
                                avatar:
                                    const Icon(Icons.lock_outline, size: 16),
                                label: Text(
                                    '${session.displayName} (You · Required)'),
                              ),
                              for (final extra in _extraIncharges)
                                Chip(
                                  label: Text(extra.fullName),
                                  onDeleted: () => setState(
                                    () => _extraIncharges.remove(extra),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (otherPersons.isNotEmpty)
                            Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: otherPersons.any(
                                            (p) => p.id == _pickerPersonId)
                                        ? _pickerPersonId
                                        : null,
                                    decoration: const InputDecoration(
                                      labelText: 'Add co-incharge (optional)',
                                      border: OutlineInputBorder(),
                                      isDense: true,
                                    ),
                                    items: [
                                      for (final p in otherPersons)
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
                                    final match = otherPersons.firstWhere(
                                      (p) => p.id == _pickerPersonId,
                                    );
                                    setState(() {
                                      _extraIncharges.add(match);
                                      _pickerPersonId = null;
                                    });
                                  },
                                  child: const Text('Add'),
                                ),
                              ],
                            ),
                          const SizedBox(height: 14),
                          OutlinedButton(
                            onPressed: () => _addToDraft(session),
                            child: const Text('+ Add to draft list'),
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(_error!, style: const TextStyle(color: Colors.red)),
                  ],
                  if (_draftList.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    Text(
                      'Draft List (${_draftList.length})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    for (final item in _draftList)
                      Card(
                        child: ListTile(
                          title: Text(
                            '${_days[item.dayOfWeek - 1]} '
                            '${item.fromHour.toString().padLeft(2, '0')}:00–'
                            '${item.toHour.toString().padLeft(2, '0')}:00 · '
                            '${item.roomLabel}',
                          ),
                          subtitle: Text(
                            '${item.courseOrSubject} · In-charge: ${item.inchargeNamesLabel}',
                          ),
                          trailing: IconButton(
                            icon: const Icon(Icons.close),
                            onPressed: () =>
                                setState(() => _draftList.remove(item)),
                          ),
                        ),
                      ),
                    const SizedBox(height: 10),
                    FilledButton(
                      onPressed:
                          _submitting ? null : () => _submitDrafts(session),
                      child: Text(
                        _submitting
                            ? 'Submitting...'
                            : _draftList.length == 1
                                ? 'Submit Single Weekly Request'
                                : 'Submit Whole Timetable (${_draftList.length} slots)',
                      ),
                    ),
                  ],
                ] else ...[
                  if (_loadingApproved)
                    const Center(child: CircularProgressIndicator())
                  else if (_approvedClasses.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(16),
                        child: Text('No approved weekly classes for this section.'),
                      ),
                    )
                  else
                    for (final item in _approvedClasses)
                      Card(
                        child: ListTile(
                          title: Text(
                            '${_days[item.dayOfWeek - 1]} ${item.startTime}–${item.endTime} · '
                            '${item.building} ${item.roomCode}',
                          ),
                          subtitle: Text(item.courseOrSubject),
                          trailing: item.removalPending
                              ? const Chip(label: Text('Removal Pending'))
                              : OutlinedButton(
                                  onPressed: () => _sendRemoval(session, item),
                                  child: const Text('Request Removal'),
                                ),
                        ),
                      ),
                ],
              ],
            ),
    );
  }
}
