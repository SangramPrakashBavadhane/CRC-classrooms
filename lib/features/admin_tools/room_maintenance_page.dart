import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/session_provider.dart';
import 'api/room_maintenance_api.dart';

/// Option 11: Room Maintenance Page (toggle rooms Active / Under Maintenance).
class RoomMaintenancePage extends ConsumerStatefulWidget {
  const RoomMaintenancePage({super.key});

  @override
  ConsumerState<RoomMaintenancePage> createState() =>
      _RoomMaintenancePageState();
}

class _RoomMaintenancePageState extends ConsumerState<RoomMaintenancePage> {
  List<MaintenanceRoomItem> _rooms = [];
  String _selectedBuilding = 'CRC';
  int? _selectedFloor; // null = All floors

  bool _loading = true;
  bool _updating = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final session = ref.read(sessionProvider);
      final rooms = await RoomMaintenanceApi.fetchAllRooms(session);
      if (!mounted) return;
      final buildings = rooms.map((r) => r.building).toSet().toList()..sort();
      setState(() {
        _rooms = rooms;
        if (!buildings.contains(_selectedBuilding) && buildings.isNotEmpty) {
          _selectedBuilding = buildings.first;
        }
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

  Future<void> _toggleRoom(MaintenanceRoomItem room, bool makeActive) async {
    String? note;
    if (!makeActive) {
      final ctrl = TextEditingController(text: room.maintenanceNote ?? '');
      final result = await showDialog<String>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Mark ${room.label} as Maintenance?'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(
              labelText: 'Maintenance note (optional)',
              hintText: 'e.g. Projector / AC repair',
              border: OutlineInputBorder(),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(ctrl.text.trim()),
              child: const Text('Mark Maintenance'),
            ),
          ],
        ),
      );
      ctrl.dispose();
      if (result == null) return;
      note = result;
    }

    setState(() => _updating = true);
    try {
      final session = ref.read(sessionProvider);
      await RoomMaintenanceApi.setRoomMaintenance(
        session: session,
        roomId: room.id,
        roomLabel: room.label,
        isActive: makeActive,
        maintenanceNote: note,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            makeActive
                ? '${room.label} is now Active.'
                : '${room.label} marked under Maintenance.',
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _updating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final buildings = _rooms.map((r) => r.building).toSet().toList()..sort();
    final bRooms = _rooms.where((r) => r.building == _selectedBuilding).toList();
    final floors = bRooms.map((r) => r.floorNumber).toSet().toList()..sort();
    final visible = bRooms
        .where((r) => _selectedFloor == null || r.floorNumber == _selectedFloor)
        .toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Room Maintenance'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_error!, style: const TextStyle(color: Colors.red)),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : Column(
                  children: [
                    Container(
                      color: Colors.white,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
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
                              isDense: true,
                            ),
                            items: [
                              for (final b in buildings)
                                DropdownMenuItem(value: b, child: Text(b)),
                            ],
                            onChanged: (v) {
                              if (v != null) {
                                setState(() {
                                  _selectedBuilding = v;
                                  _selectedFloor = null;
                                });
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('All Floors'),
                                  selected: _selectedFloor == null,
                                  visualDensity: VisualDensity.compact,
                                  onSelected: (_) =>
                                      setState(() => _selectedFloor = null),
                                ),
                                const SizedBox(width: 6),
                                for (final f in floors) ...[
                                  ChoiceChip(
                                    label: Text('F$f'),
                                    selected: _selectedFloor == f,
                                    visualDensity: VisualDensity.compact,
                                    onSelected: (_) =>
                                        setState(() => _selectedFloor = f),
                                  ),
                                  const SizedBox(width: 6),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const Divider(height: 1),
                    Expanded(
                      child: ListView.separated(
                        padding: const EdgeInsets.all(14),
                        itemCount: visible.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 8),
                        itemBuilder: (_, index) {
                          final r = visible[index];
                          return Card(
                            child: ListTile(
                              title: Text(
                                '${r.label} (Cap ${r.capacity})',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              subtitle: Text(
                                r.isActivePermanent
                                    ? 'Floor ${r.floorNumber} · Active'
                                    : 'Floor ${r.floorNumber} · Maintenance'
                                        '${r.maintenanceNote != null ? ' — ${r.maintenanceNote}' : ''}',
                                style: TextStyle(
                                  color: r.isActivePermanent
                                      ? Colors.green.shade800
                                      : Colors.red.shade700,
                                ),
                              ),
                              trailing: Switch(
                                value: r.isActivePermanent,
                                onChanged: _updating
                                    ? null
                                    : (val) => _toggleRoom(r, val),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
    );
  }
}
