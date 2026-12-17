import 'package:intl/intl.dart';
import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../../models/room.dart';
import 'rooms_with_date_and_building.dart';

/// Structured output returned by FindAppropriateRoomsApi.fetch().
class FindRoomsResult {
  final List<String> buildings;
  final List<int> floorsInSelectedBuilding;
  final List<Room> availableRooms;

  const FindRoomsResult({
    required this.buildings,
    required this.floorsInSelectedBuilding,
    required this.availableRooms,
  });
}

/// Formats minutes from midnight (0..1440) as 'HH:MM' (e.g. 570 -> '09:30').
String formatMinutesHm(int totalMinutes) {
  final h = (totalMinutes ~/ 60).toString().padLeft(2, '0');
  final m = (totalMinutes % 60).toString().padLeft(2, '0');
  return '$h:$m';
}

/// Backend function for Find Available Rooms (Power 2):
/// Checks power, 7-day IST date window, half/full-hour time window, and building existence,
/// then finds all active rooms free across the whole [fromMinutes, toMinutes) window
/// using `rooms` + `scheduled_slots`.
class FindAppropriateRoomsApi {
  static Future<FindRoomsResult> fetch({
    required SessionState session,
    required DateTime date,
    required int fromMinutes, // multiple of 30 (0..1410)
    required int toMinutes, // multiple of 30 (30..1440)
    required String building, // 'CRC', another building, or '-' for All
    required int? floor, // null means '-' (All floors)
    required int? minCapacity, // null means '-' (Any capacity)
  }) async {
    // 1. Power check (ID 2)
    if (!session.hasPower(AppPowers.findAvailableRooms)) {
      throw Exception(
        'Permission denied: find_available_rooms power is required.',
      );
    }

    // 2. Date range check (Today .. Today + 6 IST)
    final todayIst = currentIstDate();
    final maxDate = todayIst.add(const Duration(days: 6));
    final targetDate = DateTime(date.year, date.month, date.day);

    if (targetDate.isBefore(todayIst) || targetDate.isAfter(maxDate)) {
      throw Exception(
        'Date out of range: only ${DateFormat('d MMM').format(todayIst)} '
        'to ${DateFormat('d MMM').format(maxDate)} is allowed.',
      );
    }

    // 3. Half-hour / full-hour time window check
    if (fromMinutes < 0 ||
        toMinutes > 1440 ||
        fromMinutes % 30 != 0 ||
        toMinutes % 30 != 0) {
      throw Exception('Times must be in full or half-hour steps (:00 or :30).');
    }
    if (toMinutes <= fromMinutes) {
      throw Exception('End time must be after start time.');
    }

    final targetDateStr = DateFormat('yyyy-MM-dd').format(targetDate);
    final trimmedBuilding = building.trim();
    final client = SupabaseConfig.client;

    // 4. Query `rooms` and `scheduled_slots` (WEEKLY, SINGLE, OVERRIDE) in parallel
    final results = await Future.wait([
      client
          .from('rooms')
          .select()
          .order('building', ascending: true)
          .order('floor_number', ascending: true)
          .order('room_code', ascending: true),
      client
          .from('scheduled_slots')
          .select('room_id, start_time, end_time')
          .eq('slot_date', targetDateStr)
          .eq('is_toggled_off', false),
    ]);

    final allRooms = (results[0] as List<dynamic>)
        .map((r) => Room.fromJson(r as Map<String, dynamic>))
        .toList();
    final slotRows = (results[1] as List<dynamic>).cast<Map<String, dynamic>>();

    // 5. Verify building exists (unless '-')
    final buildings = allRooms.map((r) => r.building).toSet().toList()..sort();
    if (trimmedBuilding != '-' && !buildings.contains(trimmedBuilding)) {
      throw Exception('Building "$trimmedBuilding" does not exist.');
    }

    // Collect floors only for the currently selected building (or all if '-')
    final floorsInBuilding = allRooms
        .where((r) => trimmedBuilding == '-' || r.building == trimmedBuilding)
        .map((r) => r.floorNumber)
        .toSet()
        .toList()
      ..sort();

    // 6. Find rooms that have ANY overlapping busy/blocked slot in [fromMinutes, toMinutes)
    final Set<String> busyRoomIds = {};
    for (final row in slotRows) {
      final slotStart = _toMinutes((row['start_time'] as String?) ?? '00:00:00');
      final slotEnd = _toMinutes((row['end_time'] as String?) ?? '00:00:00');
      if (slotStart < toMinutes && slotEnd > fromMinutes) {
        busyRoomIds.add(row['room_id'] as String);
      }
    }

    // 7. Filter available rooms ('-' / null skips that column filter)
    final available = allRooms.where((room) {
      if (!room.isActivePermanent) return false;
      if (trimmedBuilding != '-' && room.building != trimmedBuilding) {
        return false;
      }
      if (floor != null && room.floorNumber != floor) return false;
      if (minCapacity != null && room.capacity < minCapacity) return false;
      if (busyRoomIds.contains(room.id)) return false;
      return true;
    }).toList();

    return FindRoomsResult(
      buildings: buildings,
      floorsInSelectedBuilding: floorsInBuilding,
      availableRooms: available,
    );
  }

  static int _toMinutes(String pgTime) {
    final parts = pgTime.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return h * 60 + m;
  }
}
