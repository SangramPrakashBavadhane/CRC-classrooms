import 'dart:math';
import 'package:intl/intl.dart';
import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../../models/room.dart';
import '../../rooms/api/find_appropriate_rooms.dart';
import '../../rooms/api/rooms_with_date_and_building.dart';
import '../../auth/api/position_request_api.dart';

class PersonOption {
  final String id;
  final String fullName;

  const PersonOption({required this.id, required this.fullName});
}

class RequestFormLookups {
  final List<Room> activeRooms;
  final List<SectionOption> sections;
  final List<PersonOption> persons;
  final String? lockedCrSectionId;

  const RequestFormLookups({
    required this.activeRooms,
    required this.sections,
    required this.persons,
    this.lockedCrSectionId,
  });
}

class WeeklySlotDraftInput {
  final int dayOfWeek;
  final int fromHour;
  final int toHour;
  final String roomId;
  final String roomLabel;
  final String courseOrSubject;
  final List<String> inchargePersonIds;
  final String inchargeNamesLabel;

  const WeeklySlotDraftInput({
    required this.dayOfWeek,
    required this.fromHour,
    required this.toHour,
    required this.roomId,
    required this.roomLabel,
    required this.courseOrSubject,
    required this.inchargePersonIds,
    required this.inchargeNamesLabel,
  });
}

class ApprovedWeeklyItem {
  final String id;
  final String roomCode;
  final String building;
  final int dayOfWeek;
  final String startTime;
  final String endTime;
  final String courseOrSubject;
  final String sectionLabel;
  final bool removalPending;

  const ApprovedWeeklyItem({
    required this.id,
    required this.roomCode,
    required this.building,
    required this.dayOfWeek,
    required this.startTime,
    required this.endTime,
    required this.courseOrSubject,
    required this.sectionLabel,
    required this.removalPending,
  });
}

class MySingleRequestItem {
  final String id;
  final String roomLabel;
  final String targetDate;
  final String timeRange;
  final String purpose;
  final String sectionLabel;
  final String inchargeNames;
  final String status;
  final String? remark;

  const MySingleRequestItem({
    required this.id,
    required this.roomLabel,
    required this.targetDate,
    required this.timeRange,
    required this.purpose,
    required this.sectionLabel,
    required this.inchargeNames,
    required this.status,
    this.remark,
  });
}

class MyWeeklyRequestItem {
  final String id;
  final String requestType;
  final String roomLabel;
  final int dayOfWeek;
  final String timeRange;
  final String subject;
  final String sectionLabel;
  final String status;
  final String? remark;
  final bool isGrouped;

  const MyWeeklyRequestItem({
    required this.id,
    required this.requestType,
    required this.roomLabel,
    required this.dayOfWeek,
    required this.timeRange,
    required this.subject,
    required this.sectionLabel,
    required this.status,
    this.remark,
    required this.isGrouped,
  });
}

class MyRequestsResult {
  final List<MySingleRequestItem> singleRequests;
  final List<MyWeeklyRequestItem> weeklyRequests;

  const MyRequestsResult({
    required this.singleRequests,
    required this.weeklyRequests,
  });
}

/// Backend API for Options 4, 5, and 6:
/// - Request Single Slot (#5)
/// - Request Weekly Timetable (#6)
/// - My Requests Status Viewer (#4)
class RequestApi {
  static Future<RequestFormLookups> fetchFormLookups(
    SessionState session,
  ) async {
    final client = SupabaseConfig.client;
    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('rooms')
          .select()
          .eq('is_active_permanent', true)
          .order('building')
          .order('floor_number')
          .order('room_code'),
      PositionRequestApi.fetchLookups(),
      client.from('persons').select('id, full_name').order('full_name'),
    ]);

    final rooms = (res[0] as List<dynamic>)
        .map((r) => Room.fromJson(r as Map<String, dynamic>))
        .toList();
    final posLookups = res[1] as PositionFormLookups;
    final persons = (res[2] as List<dynamic>)
        .map(
          (p) => PersonOption(
            id: p['id'] as String,
            fullName: p['full_name'] as String,
          ),
        )
        .toList();

    // If logged in as CR, look up their locked cr_profiles.section_id
    String? lockedCrSectionId;
    if (session.roleLabel.toUpperCase() == 'CR' &&
        session.personId != 'guest' &&
        session.personId.isNotEmpty) {
      final personRow = await client
          .from('persons')
          .select('cr_profile_id')
          .eq('id', session.personId)
          .maybeSingle();
      final crId = personRow?['cr_profile_id'] as String?;
      if (crId != null) {
        final crRow = await client
            .from('cr_profiles')
            .select('section_id')
            .eq('id', crId)
            .maybeSingle();
        lockedCrSectionId = crRow?['section_id'] as String?;
      }
    }

    return RequestFormLookups(
      activeRooms: rooms,
      sections: posLookups.sections,
      persons: persons,
      lockedCrSectionId: lockedCrSectionId,
    );
  }

  /// #5: Submit Single-Slot Request (writes ONLY `requests_singleslot` as PENDING).
  static Future<void> submitSingleSlot({
    required SessionState session,
    required String roomId,
    required DateTime targetDate,
    required int fromMinutes,
    required int toMinutes,
    required String purpose,
    String? sectionId,
    required List<String> extraInchargeIds,
  }) async {
    if (!session.hasPower(AppPowers.requestSingleSlot)) {
      throw Exception('Permission denied: request_single_slot power required.');
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      throw Exception('Guests cannot submit booking requests. Please log in.');
    }
    if (purpose.trim().isEmpty) {
      throw Exception('Purpose / subject is required.');
    }

    final todayIst = currentIstDate();
    final maxDate = todayIst.add(const Duration(days: 6));
    final dateOnly = DateTime(targetDate.year, targetDate.month, targetDate.day);
    if (dateOnly.isBefore(todayIst) || dateOnly.isAfter(maxDate)) {
      throw Exception(
        'Target date must be within ${DateFormat('d MMM').format(todayIst)} '
        'to ${DateFormat('d MMM').format(maxDate)}.',
      );
    }

    if (fromMinutes < 0 ||
        toMinutes > 1440 ||
        fromMinutes % 30 != 0 ||
        toMinutes % 30 != 0 ||
        toMinutes <= fromMinutes) {
      throw Exception('Select a valid :00 or :30 time window.');
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(dateOnly);
    final client = SupabaseConfig.client;

    // Pre-check: room is active and not already occupied/blocked in scheduled_slots
    final roomRow = await client
        .from('rooms')
        .select('building, is_active_permanent, room_code')
        .eq('id', roomId)
        .single();
    if ((roomRow['is_active_permanent'] as bool?) == false) {
      throw Exception('Room ${roomRow['room_code']} is under maintenance.');
    }

    final existingSlots = await client
        .from('scheduled_slots')
        .select('start_time, end_time, source_type')
        .eq('room_id', roomId)
        .eq('slot_date', dateStr)
        .eq('is_toggled_off', false);

    for (final s in (existingSlots as List<dynamic>)) {
      final sStart = _toMinutes(s['start_time'] as String);
      final sEnd = _toMinutes(s['end_time'] as String);
      if (sStart < toMinutes && sEnd > fromMinutes) {
        throw Exception(
          'Room ${roomRow['room_code']} is already occupied/blocked at that time.',
        );
      }
    }

    // Compulsory sender + optional extra in-charges
    final inchargeIds = <String>{
      session.personId,
      ...extraInchargeIds.where((id) => id.isNotEmpty),
    }.toList();

    final inserted = await client
        .from('requests_singleslot')
        .insert({
          'requester_person_id': session.personId,
          'room_id': roomId,
          'section_id': (sectionId == null || sectionId.isEmpty) ? null : sectionId,
          'incharge_person_ids': inchargeIds,
          'target_date': dateStr,
          'start_time': '${formatMinutesHm(fromMinutes)}:00',
          'end_time': _pgTime(toMinutes),
          'purpose': purpose.trim(),
          'status': 'PENDING',
        })
        .select('id')
        .single();

    final roomLabel = '${roomRow['building']} ${roomRow['room_code']}';
    final timeRange =
        '${formatMinutesHm(fromMinutes)}–${formatMinutesHm(toMinutes)}';
    await PositionRequestApi.notifyAdmins(
      title: 'New Single-Slot Room Request',
      body:
          '**${session.displayName}** requested **$roomLabel** on **$dateStr** '
          '(**$timeRange**) for **${purpose.trim()}**. '
          'Open Approval Page → Single Slots to review.',
      relatedTable: 'requests_singleslot',
      relatedId: inserted['id'] as String?,
    );
  }

  /// #6: Submit 1 weekly slot or grouped timetable batch (`ADD`, `PENDING`).
  static Future<void> submitWeeklyTimetable({
    required SessionState session,
    required String sectionId,
    required List<WeeklySlotDraftInput> slots,
  }) async {
    if (!session.hasPower(AppPowers.requestWeeklyTimetable)) {
      throw Exception(
        'Permission denied: request_weekly_timetable power required.',
      );
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      throw Exception('Guests cannot submit timetable requests.');
    }
    if (slots.isEmpty) {
      throw Exception('Add at least one slot before submitting.');
    }

    // Validate full-hour intervals + internal batch overlaps
    for (int i = 0; i < slots.length; i++) {
      final a = slots[i];
      if (a.toHour <= a.fromHour) {
        throw Exception('End hour must be after start hour.');
      }
      for (int j = i + 1; j < slots.length; j++) {
        final b = slots[j];
        if (a.roomId == b.roomId &&
            a.dayOfWeek == b.dayOfWeek &&
            a.fromHour < b.toHour &&
            a.toHour > b.fromHour) {
          throw Exception(
            'Draft has overlapping slots in ${a.roomLabel} on day ${a.dayOfWeek}.',
          );
        }
      }
    }

    final client = SupabaseConfig.client;

    // Check overlaps against currently active `weekly_allotments`
    final activeWeekly = await client
        .from('weekly_allotments')
        .select('room_id, day_of_week, start_time, end_time')
        .eq('is_active', true);

    for (final slot in slots) {
      final sMin = slot.fromHour * 60;
      final eMin = slot.toHour * 60;
      for (final w in (activeWeekly as List<dynamic>)) {
        if (w['room_id'] == slot.roomId &&
            (w['day_of_week'] as num).toInt() == slot.dayOfWeek) {
          final wStart = _toMinutes(w['start_time'] as String);
          final wEnd = _toMinutes(w['end_time'] as String);
          if (wStart < eMin && wEnd > sMin) {
            throw Exception(
              'Conflict: ${slot.roomLabel} already has an approved weekly class at that time.',
            );
          }
        }
      }
    }

    // Multiple slots share a batch_id (Grouped Block); single slot keeps batch_id null (Single card)
    final String? batchId = slots.length > 1 ? _generateUuidV4() : null;

    final rows = slots.map((s) {
      final inchargeIds = <String>{
        session.personId,
        ...s.inchargePersonIds,
      }.toList();

      return {
        'batch_id': batchId,
        'request_type': 'ADD',
        'requester_person_id': session.personId,
        'room_id': s.roomId,
        'section_id': sectionId,
        'incharge_person_ids': inchargeIds,
        'day_of_week': s.dayOfWeek,
        'start_time': '${s.fromHour.toString().padLeft(2, '0')}:00:00',
        'end_time': '${s.toHour.toString().padLeft(2, '0')}:00:00',
        'course_or_subject': s.courseOrSubject.trim(),
        'status': 'PENDING',
      };
    }).toList();

    await client.from('requests_weekly_tt').insert(rows);

    await PositionRequestApi.notifyAdmins(
      title: 'New Weekly Timetable Request (${slots.length} slot(s))',
      body:
          '**${session.displayName}** submitted **${slots.length}** weekly slot(s) '
          '(e.g. **${slots.first.courseOrSubject}** in **${slots.first.roomLabel}**). '
          'Open Approval Page → Weekly TT to review.',
      relatedTable: 'requests_weekly_tt',
    );
  }

  /// #6: Fetch active approved weekly classes for a section + pending removal flags.
  static Future<List<ApprovedWeeklyItem>> fetchApprovedWeeklyForSection(
    String sectionId,
  ) async {
    final client = SupabaseConfig.client;
    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('weekly_allotments')
          .select()
          .eq('section_id', sectionId)
          .eq('is_active', true)
          .order('day_of_week')
          .order('start_time'),
      client
          .from('requests_weekly_tt')
          .select('target_weekly_allotment_id')
          .eq('request_type', 'REMOVE')
          .eq('status', 'PENDING'),
      client.from('rooms').select('id, building, room_code'),
      PositionRequestApi.fetchLookups(),
    ]);

    final waRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final remRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[2] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[3] as PositionFormLookups;

    final pendingRemovalIds = remRows
        .map((r) => r['target_weekly_allotment_id'] as String?)
        .whereType<String>()
        .toSet();
    final roomById = {for (final r in roomRows) r['id'] as String: r};
    final secById = {for (final s in lookups.sections) s.id: s.label};

    return waRows.map((w) {
      final room = roomById[w['room_id']];
      return ApprovedWeeklyItem(
        id: w['id'] as String,
        building: (room?['building'] as String?) ?? 'CRC',
        roomCode: (room?['room_code'] as String?) ?? '-',
        dayOfWeek: (w['day_of_week'] as num).toInt(),
        startTime: _hm(w['start_time'] as String),
        endTime: _hm(w['end_time'] as String),
        courseOrSubject: w['course_or_subject'] as String,
        sectionLabel: secById[w['section_id']] ?? '',
        removalPending: pendingRemovalIds.contains(w['id']),
      );
    }).toList();
  }

  /// #6: Submit a REMOVE request for an existing approved weekly class.
  static Future<void> requestWeeklyRemoval({
    required SessionState session,
    required String weeklyAllotmentId,
  }) async {
    if (!session.hasPower(AppPowers.requestWeeklyTimetable)) {
      throw Exception(
        'Permission denied: request_weekly_timetable power required.',
      );
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      throw Exception('Please log in to request removal.');
    }

    final client = SupabaseConfig.client;
    final wa = await client
        .from('weekly_allotments')
        .select()
        .eq('id', weeklyAllotmentId)
        .single();

    final existing = await client
        .from('requests_weekly_tt')
        .select('id')
        .eq('target_weekly_allotment_id', weeklyAllotmentId)
        .eq('request_type', 'REMOVE')
        .eq('status', 'PENDING')
        .maybeSingle();
    if (existing != null) {
      throw Exception('A removal request for this class is already pending.');
    }

    final inserted = await client
        .from('requests_weekly_tt')
        .insert({
          'request_type': 'REMOVE',
          'target_weekly_allotment_id': weeklyAllotmentId,
          'requester_person_id': session.personId,
          'room_id': wa['room_id'],
          'section_id': wa['section_id'],
          'incharge_person_ids': wa['incharge_person_ids'],
          'day_of_week': wa['day_of_week'],
          'start_time': wa['start_time'],
          'end_time': wa['end_time'],
          'course_or_subject': wa['course_or_subject'],
          'status': 'PENDING',
        })
        .select('id')
        .single();

    final dayIdx = ((wa['day_of_week'] as num).toInt() - 1).clamp(0, 6);
    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    await PositionRequestApi.notifyAdmins(
      title: 'Weekly Class Removal Request',
      body:
          '**${session.displayName}** requested to **REMOVE** '
          '**${wa['course_or_subject']}** on **${days[dayIdx]}** '
          '(**${_hm(wa['start_time'] as String)}–${_hm(wa['end_time'] as String)}**). '
          'Open Approval Page → Weekly TT to review.',
      relatedTable: 'requests_weekly_tt',
      relatedId: inserted['id'] as String?,
    );
  }

  /// #4: Fetch all single-slot & weekly requests sent by the logged-in user.
  static Future<MyRequestsResult> fetchMyRequests(SessionState session) async {
    if (!session.hasPower(AppPowers.myRequests)) {
      throw Exception('Permission denied: my_requests power required.');
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      return const MyRequestsResult(singleRequests: [], weeklyRequests: []);
    }

    final client = SupabaseConfig.client;
    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('requests_singleslot')
          .select()
          .eq('requester_person_id', session.personId)
          .order('created_at', ascending: false),
      client
          .from('requests_weekly_tt')
          .select()
          .eq('requester_person_id', session.personId)
          .order('created_at', ascending: false),
      client.from('rooms').select('id, building, room_code'),
      client.from('persons').select('id, full_name'),
      PositionRequestApi.fetchLookups(),
    ]);

    final singleRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final weeklyRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[2] as List<dynamic>).cast<Map<String, dynamic>>();
    final personRows = (res[3] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[4] as PositionFormLookups;

    final roomById = {for (final r in roomRows) r['id'] as String: r};
    final personById = {
      for (final p in personRows) p['id'] as String: p['full_name'] as String,
    };
    final secById = {for (final s in lookups.sections) s.id: s.label};

    final singles = singleRows.map((row) {
      final room = roomById[row['room_id']];
      final roomLabel =
          room == null ? '-' : '${room['building']} ${room['room_code']}';
      final rawIncharge = (row['incharge_person_ids'] as List<dynamic>? ?? []);
      final inchargeNames = rawIncharge
          .map((id) => personById[id as String] ?? 'Unknown')
          .join(', ');

      return MySingleRequestItem(
        id: row['id'] as String,
        roomLabel: roomLabel,
        targetDate: row['target_date'] as String,
        timeRange:
            '${_hm(row['start_time'] as String)}–${_hm(row['end_time'] as String)}',
        purpose: row['purpose'] as String,
        sectionLabel:
            secById[row['section_id']] ?? 'General / No Section',
        inchargeNames: inchargeNames.isEmpty ? '-' : inchargeNames,
        status: row['status'] as String,
        remark: row['remark'] as String?,
      );
    }).toList();

    final weeklies = weeklyRows.map((row) {
      final room = roomById[row['room_id']];
      final roomLabel =
          room == null ? '-' : '${room['building']} ${room['room_code']}';
      return MyWeeklyRequestItem(
        id: row['id'] as String,
        requestType: row['request_type'] as String,
        roomLabel: roomLabel,
        dayOfWeek: (row['day_of_week'] as num).toInt(),
        timeRange:
            '${_hm(row['start_time'] as String)}–${_hm(row['end_time'] as String)}',
        subject: row['course_or_subject'] as String,
        sectionLabel: secById[row['section_id']] ?? '-',
        status: row['status'] as String,
        remark: row['remark'] as String?,
        isGrouped: row['batch_id'] != null,
      );
    }).toList();

    return MyRequestsResult(singleRequests: singles, weeklyRequests: weeklies);
  }

  static int _toMinutes(String pgTime) {
    final parts = pgTime.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return h * 60 + m;
  }

  static String _hm(String pgTime) {
    final parts = pgTime.split(':');
    if (parts.length < 2) return pgTime;
    return '${parts[0].padLeft(2, '0')}:${parts[1].padLeft(2, '0')}';
  }

  static String _pgTime(int totalMinutes) {
    if (totalMinutes >= 1440) return '23:59:00';
    return '${formatMinutesHm(totalMinutes)}:00';
  }

  static String _generateUuidV4() {
    final rnd = Random.secure();
    final bytes = List<int>.generate(16, (_) => rnd.nextInt(256));
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-${hex.substring(16, 20)}-'
        '${hex.substring(20)}';
  }
}
