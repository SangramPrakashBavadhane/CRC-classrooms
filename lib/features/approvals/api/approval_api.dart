import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../auth/api/position_request_api.dart';

class PendingSingleApproval {
  final String id;
  final String roomId;
  final String building;
  final String roomCode;
  final String targetDate;
  final String startTimeRaw;
  final String endTimeRaw;
  final String timeRange;
  final String sectionIdOrEmpty;
  final String sectionLabel;
  final String purpose;
  final String requesterPersonId;
  final String requesterName;
  final List<String> inchargePersonIds;
  final String inchargeNames;
  final String status;
  final String? remark;
  final bool hasConflict;

  const PendingSingleApproval({
    required this.id,
    required this.roomId,
    required this.building,
    required this.roomCode,
    required this.targetDate,
    required this.startTimeRaw,
    required this.endTimeRaw,
    required this.timeRange,
    required this.sectionIdOrEmpty,
    required this.sectionLabel,
    required this.purpose,
    required this.requesterPersonId,
    required this.requesterName,
    required this.inchargePersonIds,
    required this.inchargeNames,
    required this.status,
    this.remark,
    required this.hasConflict,
  });
}

class PendingWeeklySlot {
  final String id;
  final String? batchId;
  final String requestType; // 'ADD' | 'REMOVE'
  final String? targetWeeklyAllotmentId;
  final String roomId;
  final String roomLabel;
  final String sectionId;
  final String sectionLabel;
  final String requesterName;
  final List<String> inchargePersonIds;
  final int dayOfWeek;
  final String startTimeRaw;
  final String endTimeRaw;
  final String timeRange;
  final String subject;
  final String status;

  const PendingWeeklySlot({
    required this.id,
    this.batchId,
    required this.requestType,
    this.targetWeeklyAllotmentId,
    required this.roomId,
    required this.roomLabel,
    required this.sectionId,
    required this.sectionLabel,
    required this.requesterName,
    required this.inchargePersonIds,
    required this.dayOfWeek,
    required this.startTimeRaw,
    required this.endTimeRaw,
    required this.timeRange,
    required this.subject,
    required this.status,
  });
}

class PendingWeeklyBatch {
  final String batchId;
  final String requesterName;
  final String sectionLabel;
  final List<PendingWeeklySlot> slots;

  const PendingWeeklyBatch({
    required this.batchId,
    required this.requesterName,
    required this.sectionLabel,
    required this.slots,
  });
}

class PendingWeeklyInbox {
  final List<PendingWeeklyBatch> groupedBlocks;
  final List<PendingWeeklySlot> singleClassroomReqs;

  const PendingWeeklyInbox({
    required this.groupedBlocks,
    required this.singleClassroomReqs,
  });
}

class PendingPositionApproval {
  final String profileId;
  final String roleType; // 'CR' | 'PROFESSOR'
  final String fullName;
  final String email;
  final String phone;
  final String details;
  final String code;
  final String status;

  const PendingPositionApproval({
    required this.profileId,
    required this.roleType,
    required this.fullName,
    required this.email,
    required this.phone,
    required this.details,
    required this.code,
    required this.status,
  });
}

/// Backend API for Option 3: Approval Page (Single Slots, Weekly TT, Positions).
class ApprovalApi {
  static void _requireApprovalPower(SessionState session) {
    if (!session.hasPower(AppPowers.approvalPage)) {
      throw Exception('Permission denied: approval_page power required.');
    }
  }

  static String? _reviewerId(SessionState session) =>
      (session.personId == 'guest' || session.personId.isEmpty)
          ? null
          : session.personId;

  // =========================================================================
  // TAB 1: SINGLE-SLOT APPROVALS
  // =========================================================================
  static Future<List<PendingSingleApproval>> fetchPendingSingleSlots(
    SessionState session,
  ) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;

    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('requests_singleslot')
          .select()
          .eq('status', 'PENDING')
          .order('target_date')
          .order('start_time'),
      client.from('rooms').select('id, building, room_code, is_active_permanent'),
      client.from('persons').select('id, full_name'),
      client
          .from('scheduled_slots')
          .select('room_id, slot_date, start_time, end_time')
          .eq('is_toggled_off', false),
      PositionRequestApi.fetchLookups(),
    ]);

    final reqRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final personRows = (res[2] as List<dynamic>).cast<Map<String, dynamic>>();
    final slotRows = (res[3] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[4] as PositionFormLookups;

    final roomById = {for (final r in roomRows) r['id'] as String: r};
    final personById = {
      for (final p in personRows) p['id'] as String: p['full_name'] as String,
    };
    final secById = {for (final s in lookups.sections) s.id: s.label};

    return reqRows.map((row) {
      final roomId = row['room_id'] as String;
      final room = roomById[roomId];
      final targetDate = row['target_date'] as String;
      final sRaw = row['start_time'] as String;
      final eRaw = row['end_time'] as String;
      final sMin = _toMinutes(sRaw);
      final eMin = _toMinutes(eRaw);

      bool conflict = (room?['is_active_permanent'] as bool?) == false;
      if (!conflict) {
        for (final s in slotRows) {
          if (s['room_id'] == roomId && s['slot_date'] == targetDate) {
            final ss = _toMinutes(s['start_time'] as String);
            final se = _toMinutes(s['end_time'] as String);
            if (ss < eMin && se > sMin) {
              conflict = true;
              break;
            }
          }
        }
      }

      final inchargeIds = (row['incharge_person_ids'] as List<dynamic>? ?? [])
          .cast<String>();
      final inchargeNames = inchargeIds
          .map((id) => personById[id] ?? 'Unknown')
          .join(', ');

      return PendingSingleApproval(
        id: row['id'] as String,
        roomId: roomId,
        building: (room?['building'] as String?) ?? 'CRC',
        roomCode: (room?['room_code'] as String?) ?? '-',
        targetDate: targetDate,
        startTimeRaw: sRaw,
        endTimeRaw: eRaw,
        timeRange: '${_hm(sRaw)}–${_hm(eRaw)}',
        sectionIdOrEmpty: (row['section_id'] as String?) ?? '',
        sectionLabel: secById[row['section_id']] ?? 'General / No Section',
        purpose: row['purpose'] as String,
        requesterPersonId: row['requester_person_id'] as String,
        requesterName: personById[row['requester_person_id']] ?? 'Unknown',
        inchargePersonIds: inchargeIds,
        inchargeNames: inchargeNames.isEmpty ? '-' : inchargeNames,
        status: row['status'] as String,
        remark: row['remark'] as String?,
        hasConflict: conflict,
      );
    }).toList();
  }

  static Future<void> approveSingleSlot({
    required SessionState session,
    required PendingSingleApproval req,
  }) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;

    // 1. Re-check room is active and zero overlap in scheduled_slots
    final roomRow = await client
        .from('rooms')
        .select('is_active_permanent, room_code')
        .eq('id', req.roomId)
        .single();
    if ((roomRow['is_active_permanent'] as bool?) == false) {
      throw Exception('Room ${roomRow['room_code']} is under maintenance.');
    }

    final reqStart = _toMinutes(req.startTimeRaw);
    final reqEnd = _toMinutes(req.endTimeRaw);

    final busyRows = await client
        .from('scheduled_slots')
        .select('start_time, end_time')
        .eq('room_id', req.roomId)
        .eq('slot_date', req.targetDate)
        .eq('is_toggled_off', false);

    for (final s in (busyRows as List<dynamic>)) {
      final sStart = _toMinutes(s['start_time'] as String);
      final sEnd = _toMinutes(s['end_time'] as String);
      if (sStart < reqEnd && sEnd > reqStart) {
        throw Exception(
          'Conflict: ${req.building} ${req.roomCode} is already booked/blocked at ${req.timeRange}.',
        );
      }
    }

    // 2. Insert into scheduled_slots (SINGLE)
    await client.from('scheduled_slots').insert({
      'room_id': req.roomId,
      'slot_date': req.targetDate,
      'start_time': req.startTimeRaw,
      'end_time': req.endTimeRaw,
      'source_type': 'SINGLE',
      'weekly_allotment_id': null,
      'course_or_purpose': req.purpose,
      'section_id': req.sectionIdOrEmpty.isEmpty ? null : req.sectionIdOrEmpty,
      'incharge_person_ids': req.inchargePersonIds,
      'organizer_person_id': req.requesterPersonId,
      'is_toggled_off': false,
    });

    // 3. Mark request APPROVED
    await client.from('requests_singleslot').update({
      'status': 'APPROVED',
      'reviewed_by': _reviewerId(session),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', req.id);

    // 4. Notify requester + co-incharges
    await PositionRequestApi.notifyPersons(
      personIds: [req.requesterPersonId, ...req.inchargePersonIds],
      title: 'Single-Slot Request Approved',
      body:
          'Your request for **${req.building} ${req.roomCode}** on **${req.targetDate}** '
          '(**${req.timeRange}**) for **${req.purpose}** was **APPROVED**.',
      relatedTable: 'requests_singleslot',
      relatedId: req.id,
    );
  }

  static Future<void> rejectOrCommentSingleSlot({
    required SessionState session,
    required String requestId,
    required String status, // 'REJECTED' | 'ALT_ROOM_OFFERED'
    required String remark,
  }) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;
    final reqRow = await client
        .from('requests_singleslot')
        .select('requester_person_id, room_id, target_date, start_time, end_time, purpose')
        .eq('id', requestId)
        .maybeSingle();

    await client.from('requests_singleslot').update({
      'status': status,
      'remark': remark.trim().isEmpty ? null : remark.trim(),
      'reviewed_by': _reviewerId(session),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', requestId);

    if (reqRow != null) {
      final isAlt = status == 'ALT_ROOM_OFFERED';
      final roomRow = await client
          .from('rooms')
          .select('building, room_code')
          .eq('id', reqRow['room_id'])
          .maybeSingle();
      final roomLabel = roomRow == null
          ? '-'
          : '${roomRow['building']} ${roomRow['room_code']}';
      final timeRange =
          '${_hm(reqRow['start_time'] as String)}–${_hm(reqRow['end_time'] as String)}';
      await PositionRequestApi.notifyPersons(
        personIds: [reqRow['requester_person_id'] as String],
        title: isAlt
            ? 'Alternate Room Suggested'
            : 'Single-Slot Request Rejected',
        body:
            'Your request for **$roomLabel** on **${reqRow['target_date']}** '
            '(**$timeRange**) for **${reqRow['purpose']}** was updated to **$status**.'
            '${remark.trim().isNotEmpty ? '\nAdmin comment: **${remark.trim()}**' : ''}',
        relatedTable: 'requests_singleslot',
        relatedId: requestId,
      );
    }
  }

  // =========================================================================
  // TAB 2: WEEKLY TIMETABLE APPROVALS
  // =========================================================================
  static Future<PendingWeeklyInbox> fetchPendingWeekly(
    SessionState session,
  ) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;

    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('requests_weekly_tt')
          .select()
          .eq('status', 'PENDING')
          .order('created_at')
          .order('day_of_week')
          .order('start_time'),
      client.from('rooms').select('id, building, room_code'),
      client.from('persons').select('id, full_name'),
      PositionRequestApi.fetchLookups(),
    ]);

    final rows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final personRows = (res[2] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[3] as PositionFormLookups;

    final roomById = {for (final r in roomRows) r['id'] as String: r};
    final personById = {
      for (final p in personRows) p['id'] as String: p['full_name'] as String,
    };
    final secById = {for (final s in lookups.sections) s.id: s.label};

    final Map<String, List<PendingWeeklySlot>> byBatch = {};
    final List<PendingWeeklySlot> singles = [];

    for (final row in rows) {
      final room = roomById[row['room_id']];
      final roomLabel =
          room == null ? '-' : '${room['building']} ${room['room_code']}';
      final sRaw = row['start_time'] as String;
      final eRaw = row['end_time'] as String;
      final batchId = row['batch_id'] as String?;

      final item = PendingWeeklySlot(
        id: row['id'] as String,
        batchId: batchId,
        requestType: row['request_type'] as String,
        targetWeeklyAllotmentId: row['target_weekly_allotment_id'] as String?,
        roomId: row['room_id'] as String,
        roomLabel: roomLabel,
        sectionId: row['section_id'] as String,
        sectionLabel: secById[row['section_id']] ?? '-',
        requesterName: personById[row['requester_person_id']] ?? 'Unknown',
        inchargePersonIds: (row['incharge_person_ids'] as List<dynamic>? ?? [])
            .cast<String>(),
        dayOfWeek: (row['day_of_week'] as num).toInt(),
        startTimeRaw: sRaw,
        endTimeRaw: eRaw,
        timeRange: '${_hm(sRaw)}–${_hm(eRaw)}',
        subject: row['course_or_subject'] as String,
        status: row['status'] as String,
      );

      if (batchId != null) {
        byBatch.putIfAbsent(batchId, () => []).add(item);
      } else {
        singles.add(item);
      }
    }

    final grouped = byBatch.entries.map((entry) {
      final first = entry.value.first;
      return PendingWeeklyBatch(
        batchId: entry.key,
        requesterName: first.requesterName,
        sectionLabel: first.sectionLabel,
        slots: entry.value,
      );
    }).toList();

    return PendingWeeklyInbox(
      groupedBlocks: grouped,
      singleClassroomReqs: singles,
    );
  }

  static Future<void> approveWeeklySlot({
    required SessionState session,
    required PendingWeeklySlot slot,
  }) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;

    if (slot.requestType == 'REMOVE') {
      if (slot.targetWeeklyAllotmentId != null) {
        await client
            .from('weekly_allotments')
            .update({'is_active': false})
            .eq('id', slot.targetWeeklyAllotmentId!);
      }
    } else {
      // Check overlaps ONLY in weekly_allotments (takes effect on next Day +7 rollover)
      final sMin = _toMinutes(slot.startTimeRaw);
      final eMin = _toMinutes(slot.endTimeRaw);
      final existing = await client
          .from('weekly_allotments')
          .select('start_time, end_time')
          .eq('room_id', slot.roomId)
          .eq('day_of_week', slot.dayOfWeek)
          .eq('is_active', true);

      for (final w in (existing as List<dynamic>)) {
        final ws = _toMinutes(w['start_time'] as String);
        final we = _toMinutes(w['end_time'] as String);
        if (ws < eMin && we > sMin) {
          throw Exception(
            'Conflict in ${slot.roomLabel} (${slot.timeRange}): already allotted.',
          );
        }
      }

      final createdBy = _reviewerId(session) ??
          (slot.inchargePersonIds.isNotEmpty
              ? slot.inchargePersonIds.first
              : throw Exception('Reviewer person_id required.'));

      await client.from('weekly_allotments').insert({
        'room_id': slot.roomId,
        'day_of_week': slot.dayOfWeek,
        'start_time': slot.startTimeRaw,
        'end_time': slot.endTimeRaw,
        'course_or_subject': slot.subject,
        'section_id': slot.sectionId,
        'incharge_person_ids': slot.inchargePersonIds,
        'is_active': true,
        'created_by': createdBy,
      });
    }

    await client.from('requests_weekly_tt').update({
      'status': 'APPROVED',
      'reviewed_by': _reviewerId(session),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', slot.id);

    final reqRow = await client
        .from('requests_weekly_tt')
        .select('requester_person_id')
        .eq('id', slot.id)
        .maybeSingle();
    if (reqRow != null) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final dayLabel = days[(slot.dayOfWeek - 1).clamp(0, 6)];
      await PositionRequestApi.notifyPersons(
        personIds: [reqRow['requester_person_id'] as String],
        title: 'Weekly Timetable Request Approved',
        body:
            'Your **${slot.requestType}** request for **${slot.subject}** '
            'in **${slot.roomLabel}** on **$dayLabel** (**${slot.timeRange}**) '
            'was **APPROVED**.',
        relatedTable: 'requests_weekly_tt',
        relatedId: slot.id,
      );
    }
  }

  static Future<void> approveWeeklyBatch({
    required SessionState session,
    required List<PendingWeeklySlot> slots,
  }) async {
    for (final slot in slots) {
      await approveWeeklySlot(session: session, slot: slot);
    }
  }

  static Future<void> rejectWeeklySlot({
    required SessionState session,
    required String requestId,
  }) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;
    final reqRow = await client
        .from('requests_weekly_tt')
        .select('requester_person_id, request_type, course_or_subject, day_of_week, start_time, end_time')
        .eq('id', requestId)
        .maybeSingle();

    await client.from('requests_weekly_tt').update({
      'status': 'REJECTED',
      'reviewed_by': _reviewerId(session),
      'updated_at': DateTime.now().toUtc().toIso8601String(),
    }).eq('id', requestId);

    if (reqRow != null) {
      const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
      final dayLabel = days[((reqRow['day_of_week'] as num).toInt() - 1).clamp(0, 6)];
      final timeRange =
          '${_hm(reqRow['start_time'] as String)}–${_hm(reqRow['end_time'] as String)}';
      await PositionRequestApi.notifyPersons(
        personIds: [reqRow['requester_person_id'] as String],
        title: 'Weekly Timetable Request Rejected',
        body:
            'Your **${reqRow['request_type']}** request for **${reqRow['course_or_subject']}** '
            'on **$dayLabel** (**$timeRange**) was **REJECTED**.',
        relatedTable: 'requests_weekly_tt',
        relatedId: requestId,
      );
    }
  }

  static Future<void> rejectWeeklyBatch({
    required SessionState session,
    required String batchId,
  }) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;
    final pendingRows = await client
        .from('requests_weekly_tt')
        .select('requester_person_id')
        .eq('batch_id', batchId)
        .eq('status', 'PENDING');
    final rowsList = (pendingRows as List<dynamic>).cast<Map<String, dynamic>>();

    await client
        .from('requests_weekly_tt')
        .update({
          'status': 'REJECTED',
          'reviewed_by': _reviewerId(session),
          'updated_at': DateTime.now().toUtc().toIso8601String(),
        })
        .eq('batch_id', batchId)
        .eq('status', 'PENDING');

    final requesters = rowsList
        .map((r) => r['requester_person_id'] as String)
        .toSet()
        .toList();
    if (requesters.isNotEmpty) {
      await PositionRequestApi.notifyPersons(
        personIds: requesters,
        title: 'Weekly Timetable Batch Rejected',
        body:
            'Your submitted weekly timetable batch (**${rowsList.length}** slot(s)) '
            'was **REJECTED** by Admin.',
        relatedTable: 'requests_weekly_tt',
      );
    }
  }

  // =========================================================================
  // TAB 3: POSITION APPROVALS
  // =========================================================================
  static Future<List<PendingPositionApproval>> fetchPendingPositions(
    SessionState session,
  ) async {
    _requireApprovalPower(session);
    final client = SupabaseConfig.client;

    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client.from('cr_profiles').select().eq('status', 'PENDING'),
      client.from('professor_profiles').select().eq('status', 'PENDING'),
      client
          .from('persons')
          .select('full_name, email, phone, cr_profile_id, professor_profile_id'),
      PositionRequestApi.fetchLookups(),
    ]);

    final crRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final profRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final personRows = (res[2] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[3] as PositionFormLookups;

    final secById = {for (final s in lookups.sections) s.id: s.label};
    final deptById = {
      for (final d in lookups.departments) d.id: '${d.shortCode} · ${d.name}',
    };
    final personByCrId = {
      for (final p in personRows)
        if (p['cr_profile_id'] != null) p['cr_profile_id'] as String: p,
    };
    final personByProfId = {
      for (final p in personRows)
        if (p['professor_profile_id'] != null)
          p['professor_profile_id'] as String: p,
    };

    final List<PendingPositionApproval> list = [];

    for (final cr in crRows) {
      final crId = cr['id'] as String;
      final p = personByCrId[crId];
      list.add(
        PendingPositionApproval(
          profileId: crId,
          roleType: 'CR',
          fullName: (p?['full_name'] as String?) ?? 'Unknown',
          email: (p?['email'] as String?) ?? '-',
          phone: (p?['phone'] as String?) ?? '-',
          details: secById[cr['section_id']] ?? '-',
          code: (cr['code'] as String?) ?? '-',
          status: cr['status'] as String,
        ),
      );
    }

    for (final pr in profRows) {
      final prId = pr['id'] as String;
      final p = personByProfId[prId];
      final dept = deptById[pr['department_id']] ?? '-';
      final desig = pr['designation'] as String?;
      list.add(
        PendingPositionApproval(
          profileId: prId,
          roleType: 'PROFESSOR',
          fullName: (p?['full_name'] as String?) ?? 'Unknown',
          email: (p?['email'] as String?) ?? '-',
          phone: (p?['phone'] as String?) ?? '-',
          details: desig != null && desig.isNotEmpty ? '$dept · $desig' : dept,
          code: (pr['code'] as String?) ?? '-',
          status: pr['status'] as String,
        ),
      );
    }

    return list;
  }

  static Future<void> reviewPosition({
    required SessionState session,
    required String roleType, // 'CR' | 'PROFESSOR'
    required String profileId,
    required bool approve,
  }) async {
    _requireApprovalPower(session);
    final table = roleType == 'CR' ? 'cr_profiles' : 'professor_profiles';
    final fkColumn = roleType == 'CR' ? 'cr_profile_id' : 'professor_profile_id';
    final status = approve ? 'APPROVED' : 'REJECTED';
    final client = SupabaseConfig.client;

    await client
        .from(table)
        .update({'status': status})
        .eq('id', profileId);

    final personRow = await client
        .from('persons')
        .select('id')
        .eq(fkColumn, profileId)
        .maybeSingle();
    if (personRow != null) {
      await PositionRequestApi.notifyPersons(
        personIds: [personRow['id'] as String],
        title: 'Position Request $status',
        body:
            'Your **$roleType** position request was **$status**.'
            '${approve ? '\nYou can now log in using your **name** and **access code**.' : ''}',
        relatedTable: table,
        relatedId: profileId,
      );
    }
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
}
