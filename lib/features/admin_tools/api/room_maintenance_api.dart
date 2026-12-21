import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';

class MaintenanceRoomItem {
  final String id;
  final String building;
  final String roomCode;
  final int floorNumber;
  final int capacity;
  final bool isActivePermanent;
  final String? maintenanceNote;

  const MaintenanceRoomItem({
    required this.id,
    required this.building,
    required this.roomCode,
    required this.floorNumber,
    required this.capacity,
    required this.isActivePermanent,
    this.maintenanceNote,
  });

  String get label => '$building $roomCode';
}

/// Backend API for Option 11: Room Maintenance & Admin Direct Slot Cancel.
class RoomMaintenanceApi {
  static bool _hasRealPersonId(SessionState session) =>
      session.personId.isNotEmpty && session.personId != 'guest';

  static Future<List<MaintenanceRoomItem>> fetchAllRooms(
    SessionState session,
  ) async {
    if (!session.hasPower(AppPowers.roomMaintenance)) {
      throw Exception('Permission denied: room_maintenance power required.');
    }

    final rows = await SupabaseConfig.client
        .from('rooms')
        .select(
          'id, building, room_code, floor_number, capacity, is_active_permanent, maintenance_note',
        )
        .order('building')
        .order('floor_number')
        .order('room_code');

    return (rows as List<dynamic>).map((r) {
      final m = r as Map<String, dynamic>;
      return MaintenanceRoomItem(
        id: m['id'] as String,
        building: (m['building'] as String?) ?? 'CRC',
        roomCode: m['room_code'] as String,
        floorNumber: (m['floor_number'] as num).toInt(),
        capacity: (m['capacity'] as num).toInt(),
        isActivePermanent: (m['is_active_permanent'] as bool?) ?? true,
        maintenanceNote: m['maintenance_note'] as String?,
      );
    }).toList();
  }

  static Future<void> setRoomMaintenance({
    required SessionState session,
    required String roomId,
    required String roomLabel,
    required bool isActive,
    String? maintenanceNote,
  }) async {
    if (!session.hasPower(AppPowers.roomMaintenance)) {
      throw Exception('Permission denied: room_maintenance power required.');
    }

    final trimmedNote =
        (!isActive && maintenanceNote != null && maintenanceNote.trim().isNotEmpty)
            ? maintenanceNote.trim()
            : null;
    final client = SupabaseConfig.client;

    await client.from('rooms').update({
      'is_active_permanent': isActive,
      'maintenance_note': trimmedNote,
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', roomId);

    await client.from('audit_logs').insert({
      'actor_person_id': _hasRealPersonId(session) ? session.personId : null,
      'action_type': 'ROOM_MAINTENANCE',
      'target_table': 'rooms',
      'target_id': roomId,
      'details': {
        'room_label': roomLabel,
        'is_active_permanent': isActive,
        'maintenance_note': trimmedNote,
      },
    });
  }

  /// Admin direct cancel for any slot (used from View Schedule details popup).
  static Future<void> cancelScheduledSlot({
    required SessionState session,
    required String slotId,
    required String roomLabel,
    required String timeRange,
  }) async {
    if (!session.hasPower(AppPowers.roomMaintenance)) {
      throw Exception('Permission denied: room_maintenance power required.');
    }

    final client = SupabaseConfig.client;
    await client
        .from('scheduled_slots')
        .update({'is_toggled_off': true})
        .eq('id', slotId);

    await client.from('audit_logs').insert({
      'actor_person_id': _hasRealPersonId(session) ? session.personId : null,
      'action_type': 'ADMIN_CANCEL_SLOT',
      'target_table': 'scheduled_slots',
      'target_id': slotId,
      'details': {
        'room_label': roomLabel,
        'time_range': timeRange,
      },
    });
  }
}
