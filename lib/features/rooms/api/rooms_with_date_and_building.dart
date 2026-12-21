import 'package:intl/intl.dart';
import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../auth/api/position_request_api.dart';

/// Current date & time in IST (Asia/Kolkata, UTC+05:30).
DateTime currentIstNow() =>
    DateTime.now().toUtc().add(const Duration(hours: 5, minutes: 30));

DateTime currentIstDate() {
  final ist = currentIstNow();
  return DateTime(ist.year, ist.month, ist.day);
}

/// Detailed info for a single occupied/blocked slot (Power 12: `view_slot_details`).
class SlotDetails {
  final String slotId;
  final String courseOrPurpose;
  final String sourceType;
  final String slotDate;
  final String timeRange;
  final String sectionLabel;
  final String inchargeNames;
  final String organizerName;

  const SlotDetails({
    required this.slotId,
    required this.courseOrPurpose,
    required this.sourceType,
    required this.slotDate,
    required this.timeRange,
    required this.sectionLabel,
    required this.inchargeNames,
    required this.organizerName,
  });
}

/// One booked or blocked time window inside a classroom (no personal details).
class ScheduleTimeSlot {
  final String slotId;
  final String slotType; // 'OCCUPIED' | 'BLOCKED'
  final String sourceType; // 'WEEKLY' | 'SINGLE' | 'OVERRIDE'
  final String startTime; // 'HH:MM'
  final String endTime; // 'HH:MM'
  final int startMinutes;
  final int endMinutes;
  final bool isLive;

  const ScheduleTimeSlot({
    required this.slotId,
    required this.slotType,
    required this.sourceType,
    required this.startTime,
    required this.endTime,
    required this.startMinutes,
    required this.endMinutes,
    required this.isLive,
  });
}

/// Classroom object returned with its building and sorted timeslots for the date.
class ClassroomSchedule {
  final String roomId;
  final String building;
  final String roomCode;
  final int floorNumber;
  final int capacity;
  final bool isActivePermanent;
  final String? maintenanceNote;
  final List<ScheduleTimeSlot> timeslots;

  const ClassroomSchedule({
    required this.roomId,
    required this.building,
    required this.roomCode,
    required this.floorNumber,
    required this.capacity,
    required this.isActivePermanent,
    this.maintenanceNote,
    required this.timeslots,
  });
}

/// Full structured response returned by RoomsWithDateAndBuildingApi.fetch().
class ViewScheduleResult {
  final DateTime date;
  final String building; // 'All' or a specific building like 'CRC'
  final List<String> buildings; // All distinct buildings in DB
  final Map<String, List<ClassroomSchedule>> roomsByBuilding;
  final List<ClassroomSchedule> classrooms; // Filtered for `building`

  const ViewScheduleResult({
    required this.date,
    required this.building,
    required this.buildings,
    required this.roomsByBuilding,
    required this.classrooms,
  });
}

/// Backend function for View Schedule (Power 1):
/// 1. Verifies `view_schedule` power, 7-day IST date range, and building exists.
/// 2. Collects all rooms across all buildings from `rooms`.
/// 3. Reads ONLY `scheduled_slots` (WEEKLY, SINGLE, OVERRIDE) to populate what each room is doing.
class RoomsWithDateAndBuildingApi {
  static Future<ViewScheduleResult> fetch({
    required SessionState session,
    required DateTime date,
    required String building,
  }) async {
    // 1. Power check (ID 1)
    if (!session.hasPower(AppPowers.viewSchedule)) {
      throw Exception('Permission denied: view_schedule power is required.');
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

    final targetDateStr = DateFormat('yyyy-MM-dd').format(targetDate);
    final trimmedBuilding = building.trim();
    final client = SupabaseConfig.client;

    // 3. Collect all rooms across all buildings + ONLY `scheduled_slots` for this date
    final results = await Future.wait([
      client
          .from('rooms')
          .select()
          .order('building', ascending: true)
          .order('floor_number', ascending: true)
          .order('room_code', ascending: true),
      client
          .from('scheduled_slots')
          .select('id, room_id, start_time, end_time, source_type')
          .eq('slot_date', targetDateStr)
          .eq('is_toggled_off', false),
    ]);

    final allRoomRows = (results[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final slotRows = (results[1] as List<dynamic>).cast<Map<String, dynamic>>();

    // 4. Verify building exists (unless 'All')
    final buildings = allRoomRows
        .map((r) => (r['building'] as String?) ?? 'CRC')
        .toSet()
        .toList()
      ..sort();

    if (trimmedBuilding != 'All' && !buildings.contains(trimmedBuilding)) {
      throw Exception('Building "$trimmedBuilding" does not exist.');
    }

    // 5. Group scheduled_slots (WEEKLY / SINGLE / OVERRIDE) by room_id
    final istNow = currentIstNow();
    final isToday = targetDate == todayIst;
    final nowMinutes = istNow.hour * 60 + istNow.minute;

    final Map<String, List<ScheduleTimeSlot>> slotsByRoom = {};
    for (final row in slotRows) {
      final roomId = row['room_id'] as String;
      final sourceType = (row['source_type'] as String?) ?? 'SINGLE';
      final startRaw = (row['start_time'] as String?) ?? '00:00:00';
      final endRaw = (row['end_time'] as String?) ?? '00:00:00';
      final startMin = _toMinutes(startRaw);
      final endMin = _toMinutes(endRaw);

      slotsByRoom.putIfAbsent(roomId, () => []).add(
            ScheduleTimeSlot(
              slotId: row['id'] as String,
              slotType: sourceType == 'OVERRIDE' ? 'BLOCKED' : 'OCCUPIED',
              sourceType: sourceType,
              startTime: _formatHm(startRaw),
              endTime: _formatHm(endRaw),
              startMinutes: startMin,
              endMinutes: endMin,
              isLive: isToday && nowMinutes >= startMin && nowMinutes < endMin,
            ),
          );
    }

    // 6. Build all classrooms grouped by building (and sorted timeslots per room)
    final Map<String, List<ClassroomSchedule>> roomsByBuilding = {};
    final List<ClassroomSchedule> allClassrooms = [];

    for (final r in allRoomRows) {
      final b = (r['building'] as String?) ?? 'CRC';
      final roomId = r['id'] as String;
      final roomSlots = List<ScheduleTimeSlot>.from(
        slotsByRoom[roomId] ?? const [],
      )..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));

      final item = ClassroomSchedule(
        roomId: roomId,
        building: b,
        roomCode: r['room_code'] as String,
        floorNumber: (r['floor_number'] as num).toInt(),
        capacity: (r['capacity'] as num).toInt(),
        isActivePermanent: (r['is_active_permanent'] as bool?) ?? true,
        maintenanceNote: r['maintenance_note'] as String?,
        timeslots: roomSlots,
      );

      roomsByBuilding.putIfAbsent(b, () => []).add(item);
      allClassrooms.add(item);
    }

    final filtered = trimmedBuilding == 'All'
        ? allClassrooms
        : (roomsByBuilding[trimmedBuilding] ?? const <ClassroomSchedule>[]);

    return ViewScheduleResult(
      date: targetDate,
      building: trimmedBuilding,
      buildings: buildings,
      roomsByBuilding: roomsByBuilding,
      classrooms: filtered,
    );
  }

  /// Fetches private details for one slot (gated by Power 12: `view_slot_details`).
  static Future<SlotDetails> fetchSlotDetails({
    required SessionState session,
    required String slotId,
  }) async {
    if (!session.hasPower(AppPowers.viewSlotDetails)) {
      throw Exception('Permission denied: view_slot_details power required.');
    }

    final client = SupabaseConfig.client;
    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('scheduled_slots')
          .select(
            'id, slot_date, start_time, end_time, source_type, course_or_purpose, '
            'section_id, incharge_person_ids, organizer_person_id',
          )
          .eq('id', slotId)
          .single(),
      client.from('persons').select('id, full_name'),
      PositionRequestApi.fetchLookups(),
    ]);

    final row = res[0] as Map<String, dynamic>;
    final personRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[2] as PositionFormLookups;

    final personById = {
      for (final p in personRows) p['id'] as String: p['full_name'] as String,
    };
    final secById = {for (final s in lookups.sections) s.id: s.label};

    final inchargeIds = (row['incharge_person_ids'] as List<dynamic>? ?? [])
        .cast<String>();
    final inchargeNames = inchargeIds
        .map((id) => personById[id] ?? 'Unknown')
        .join(', ');

    return SlotDetails(
      slotId: row['id'] as String,
      courseOrPurpose: (row['course_or_purpose'] as String?) ?? '-',
      sourceType: (row['source_type'] as String?) ?? 'SINGLE',
      slotDate: (row['slot_date'] as String?) ?? '-',
      timeRange:
          '${_formatHm((row['start_time'] as String?) ?? '00:00:00')}–'
          '${_formatHm((row['end_time'] as String?) ?? '00:00:00')}',
      sectionLabel: secById[row['section_id']] ?? 'General / No Section',
      inchargeNames: inchargeNames.isEmpty ? '-' : inchargeNames,
      organizerName: personById[row['organizer_person_id']] ?? '-',
    );
  }

  static int _toMinutes(String pgTime) {
    final parts = pgTime.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return h * 60 + m;
  }

  static String _formatHm(String pgTime) {
    final parts = pgTime.split(':');
    if (parts.length < 2) return pgTime;
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }
}
