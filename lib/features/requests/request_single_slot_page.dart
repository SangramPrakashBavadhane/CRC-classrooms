import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/session_provider.dart';
import '../../models/room.dart';
import '../auth/api/position_request_api.dart';
import '../rooms/api/find_appropriate_rooms.dart';
import '../rooms/api/rooms_with_date_and_building.dart';
import 'api/request_api.dart';

/// Option 5: Request Single Slot wired to Supabase `requests_singleslot`.
class RequestSingleSlotPage extends ConsumerStatefulWidget {
  final String? prefilledBuilding;
  final String? prefilledRoomCode;
  final DateTime? prefilledDate;
  final int? prefilledFromMinutes;
  final int? prefilledToMinutes;

  const RequestSingleSlotPage({
    super.key,
    this.prefilledBuilding,
    this.prefilledRoomCode,
    this.prefilledDate,
    this.prefilledFromMinutes,
    this.prefilledToMinutes,
  });

  @override
  ConsumerState<RequestSingleSlotPage> createState() =>
      _RequestSingleSlotPageState();
}

class _RequestSingleSlotPageState extends ConsumerState<RequestSingleSlotPage> {
  late DateTime _targetDate;
  late int _fromMinutes;
  late int _toMinutes;

  RequestFormLookups? _lookups;
  String _selectedBuilding = 'CRC';
  String? _selectedRoomId;
  String? _selectedSectionId; // null = General Event
  String? _pickerPersonId;
  final List<PersonOption> _extraIncharges = [];

  final _purposeCtrl = TextEditingController();
  bool _loading = true;
  bool _submitting = false;
  String? _error;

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
      final data = await RequestApi.fetchFormLookups(session);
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
      matchedRoom ??=
          buildingRooms.isNotEmpty ? buildingRooms.first : data.activeRooms.firstOrNull;

      setState(() {
        _lookups = data;
        _selectedBuilding = matchedRoom?.building ?? _selectedBuilding;
        _selectedRoomId = matchedRoom?.id;
        _selectedSectionId = data.lockedCrSectionId;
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
      await RequestApi.submitSingleSlot(
        session: session,
        roomId: _selectedRoomId!,
        targetDate: _targetDate,
        fromMinutes: _fromMinutes,
        toMinutes: _toMinutes,
        purpose: _purposeCtrl.text,
        sectionId: _selectedSectionId,
        extraInchargeIds: _extraIncharges.map((e) => e.id).toList(),
      );
      if (!mounted) return;
      _purposeCtrl.clear();
      setState(() => _extraIncharges.clear());
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Single-slot request sent (PENDING Admin approval).'),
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
    final otherPersons = (_lookups?.persons ?? const <PersonOption>[])
        .where(
          (p) =>
              p.id != session.personId &&
              !_extraIncharges.any((e) => e.id == p.id),
        )
        .toList();
    final toSlots = [
      for (int m = _fromMinutes + 30; m <= 1440; m += 30) m,
    ];

    return Scaffold(
      appBar: AppBar(title: const Text('Request Single Slot')),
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
                                        _toMinutes =
                                            (_fromMinutes + 60).clamp(30, 1440);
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
                                  if (v != null) setState(() => _toMinutes = v);
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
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
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _purposeCtrl,
                          decoration: const InputDecoration(
                            labelText: 'Purpose / Subject *',
                            hintText: 'e.g. DSA Extra Class',
                            border: OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 16),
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
                              avatar: const Icon(Icons.lock_outline, size: 16),
                              label: Text('${session.displayName} (You · Required)'),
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
                                  value: otherPersons
                                          .any((p) => p.id == _pickerPersonId)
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
                        if (_error != null) ...[
                          const SizedBox(height: 12),
                          Text(
                            _error!,
                            style: const TextStyle(color: Colors.red),
                          ),
                        ],
                        const SizedBox(height: 18),
                        FilledButton(
                          onPressed:
                              _submitting ? null : () => _submit(session),
                          child: Text(
                            _submitting
                                ? 'Sending...'
                                : 'Send Single-Slot Request',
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
