import 'package:intl/intl.dart';

import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../rooms/api/find_appropriate_rooms.dart';
import '../../rooms/api/rooms_with_date_and_building.dart';

class OverrideRoomOption {
  final String id;
  final String building;
  final String roomCode;
  final int floorNumber;
  final int capacity;
  final bool isActivePermanent;

  const OverrideRoomOption({
    required this.id,
    required this.building,
    required this.roomCode,
    required this.floorNumber,
    required this.capacity,
    required this.isActivePermanent,
  });

  String get label => '$building $roomCode';
}

class AffectedSlotPreview {
  final String slotId;
  final String roomId;
  final String roomLabel;
  final String slotDate;
  final String timeRange;
  final String subject;
  final List<String> inchargePersonIds;

  const AffectedSlotPreview({
    required this.slotId,
    required this.roomId,
    required this.roomLabel,
    required this.slotDate,
    required this.timeRange,
    required this.subject,
    required this.inchargePersonIds,
  });
}

class OverrideImpactPreview {
  final List<AffectedSlotPreview> affectedSlots;
  final int cancelledClassCount;
  final int uniquePersonCount;

  const OverrideImpactPreview({
    required this.affectedSlots,
    required this.cancelledClassCount,
    required this.uniquePersonCount,
  });
}

class MasterOverrideRecord {
  final String id;
  final String roomLabel;
  final String startDate;
  final String endDate;
  final String timeRange;
  final String reason;

  const MasterOverrideRecord({
    required this.id,
    required this.roomLabel,
    required this.startDate,
    required this.endDate,
    required this.timeRange,
    required this.reason,
  });
}

/// Backend API for Option 10: Master Override (7-day IST window only).
class MasterOverrideApi {
  static bool _hasRealPersonId(SessionState session) =>
      session.personId.isNotEmpty && session.personId != 'guest';

  static Future<List<OverrideRoomOption>> fetchRooms() async {
    final rows = await SupabaseConfig.client
        .from('rooms')
        .select('id, building, room_code, floor_number, capacity, is_active_permanent')
        .order('building')
        .order('floor_number')
        .order('room_code');

    return (rows as List<dynamic>).map((r) {
      final m = r as Map<String, dynamic>;
      return OverrideRoomOption(
        id: m['id'] as String,
        building: (m['building'] as String?) ?? 'CRC',
        roomCode: m['room_code'] as String,
        floorNumber: (m['floor_number'] as num).toInt(),
        capacity: (m['capacity'] as num).toInt(),
        isActivePermanent: (m['is_active_permanent'] as bool?) ?? true,
      );
    }).toList();
  }

  static Future<List<MasterOverrideRecord>> fetchActiveOverrides() async {
    final todayStr = DateFormat('yyyy-MM-dd').format(currentIstDate());
    final client = SupabaseConfig.client;

    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('master_overrides')
          .select('id, room_id, start_date, end_date, start_time, end_time, reason')
          .gte('end_date', todayStr)
          .order('start_date', ascending: true)
          .order('start_time', ascending: true),
      client.from('rooms').select('id, building, room_code'),
    ]);

    final ovRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomById = {
      for (final r in roomRows)
        r['id'] as String: '${r['building']} ${r['room_code']}',
    };

    return ovRows.map((row) {
      return MasterOverrideRecord(
        id: row['id'] as String,
        roomLabel: roomById[row['room_id']] ?? '-',
        startDate: row['start_date'] as String,
        endDate: row['end_date'] as String,
        timeRange:
            '${_hm(row['start_time'] as String)}–${_hm(row['end_time'] as String)}',
        reason: (row['reason'] as String?) ?? '-',
      );
    }).toList();
  }

  static void _validateWindow({
    required DateTime startDate,
    required DateTime endDate,
    required int fromMinutes,
    required int toMinutes,
  }) {
    final todayIst = currentIstDate();
    final maxDate = todayIst.add(const Duration(days: 6));
    final sOnly = DateTime(startDate.year, startDate.month, startDate.day);
    final eOnly = DateTime(endDate.year, endDate.month, endDate.day);

    if (sOnly.isBefore(todayIst) || eOnly.isAfter(maxDate)) {
      throw Exception(
        'Master Override dates must be within ${DateFormat('d MMM').format(todayIst)} '
        'to ${DateFormat('d MMM').format(maxDate)} (7-day window).',
      );
    }
    if (eOnly.isBefore(sOnly)) {
      throw Exception('End date cannot be before start date.');
    }
    if (fromMinutes < 0 ||
        toMinutes > 1440 ||
        fromMinutes % 30 != 0 ||
        toMinutes % 30 != 0 ||
        toMinutes <= fromMinutes) {
      throw Exception('Select a valid :00 or :30 time window.');
    }
  }

  static Future<OverrideImpactPreview> previewOverrideImpact({
    required SessionState session,
    required List<String> roomIds,
    required DateTime startDate,
    required DateTime endDate,
    required int fromMinutes,
    required int toMinutes,
  }) async {
    if (!session.hasPower(AppPowers.masterOverride)) {
      throw Exception('Permission denied: master_override power required.');
    }
    if (roomIds.isEmpty) {
      throw Exception('Select at least one room or floor.');
    }
    _validateWindow(
      startDate: startDate,
      endDate: endDate,
      fromMinutes: fromMinutes,
      toMinutes: toMinutes,
    );

    final startStr = DateFormat('yyyy-MM-dd').format(startDate);
    final endStr = DateFormat('yyyy-MM-dd').format(endDate);
    final client = SupabaseConfig.client;

    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('scheduled_slots')
          .select(
            'id, room_id, slot_date, start_time, end_time, course_or_purpose, incharge_person_ids, source_type',
          )
          .inFilter('room_id', roomIds)
          .gte('slot_date', startStr)
          .lte('slot_date', endStr)
          .eq('is_toggled_off', false)
          .neq('source_type', 'OVERRIDE')
          .order('slot_date')
          .order('start_time'),
      client.from('rooms').select('id, building, room_code'),
    ]);

    final slotRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomById = {
      for (final r in roomRows)
        r['id'] as String: '${r['building']} ${r['room_code']}',
    };

    final affected = <AffectedSlotPreview>[];
    final uniquePersons = <String>{};

    for (final row in slotRows) {
      final sRaw = row['start_time'] as String;
      final eRaw = row['end_time'] as String;
      final sMin = _toMinutes(sRaw);
      final eMin = _toMinutes(eRaw);
      if (sMin < toMinutes && eMin > fromMinutes) {
        final incharges = (row['incharge_person_ids'] as List<dynamic>? ?? [])
            .cast<String>();
        uniquePersons.addAll(incharges);

        affected.add(
          AffectedSlotPreview(
            slotId: row['id'] as String,
            roomId: row['room_id'] as String,
            roomLabel: roomById[row['room_id']] ?? '-',
            slotDate: row['slot_date'] as String,
            timeRange: '${_hm(sRaw)}–${_hm(eRaw)}',
            subject: (row['course_or_purpose'] as String?) ?? 'Class',
            inchargePersonIds: incharges,
          ),
        );
      }
    }

    return OverrideImpactPreview(
      affectedSlots: affected,
      cancelledClassCount: affected.length,
      uniquePersonCount: uniquePersons.length,
    );
  }

  /// Applies a Master Override atomically-by-sequence:
  /// 1. Inserts `master_overrides` rows (one per room)
  /// 2. Cancels (`is_toggled_off = true`) all overlapping scheduled classes
  /// 3. Inserts `OVERRIDE` block rows into `scheduled_slots`
  /// 4. Inserts `notifications` rows for every affected in-charge person
  /// 5. Logs `MASTER_OVERRIDE` into `audit_logs`
  static Future<OverrideImpactPreview> applyOverride({
    required SessionState session,
    required List<String> roomIds,
    required DateTime startDate,
    required DateTime endDate,
    required int fromMinutes,
    required int toMinutes,
    required String reason,
  }) async {
    if (!session.hasPower(AppPowers.masterOverride)) {
      throw Exception('Permission denied: master_override power required.');
    }
    final trimmedReason = reason.trim();
    if (trimmedReason.isEmpty) {
      throw Exception('Please enter a reason for the Master Override.');
    }

    final preview = await previewOverrideImpact(
      session: session,
      roomIds: roomIds,
      startDate: startDate,
      endDate: endDate,
      fromMinutes: fromMinutes,
      toMinutes: toMinutes,
    );

    final client = SupabaseConfig.client;

    // Resolve FK owner for `created_by` / `organizer_person_id`
    String ownerId;
    if (_hasRealPersonId(session)) {
      ownerId = session.personId;
    } else {
      final fallbackPerson = await client
          .from('persons')
          .select('id')
          .limit(1)
          .maybeSingle();
      if (fallbackPerson == null) {
        throw Exception('Log in as an Admin account to apply Master Override.');
      }
      ownerId = fallbackPerson['id'] as String;
    }

    final startStr = DateFormat('yyyy-MM-dd').format(startDate);
    final endStr = DateFormat('yyyy-MM-dd').format(endDate);
    final startPg = '${formatMinutesHm(fromMinutes)}:00';
    final endPg = _pgTime(toMinutes);

    // 1. Insert `master_overrides` rows
    final overrideRows = [
      for (final roomId in roomIds)
        {
          'room_id': roomId,
          'start_date': startStr,
          'end_date': endStr,
          'start_time': startPg,
          'end_time': endPg,
          'reason': trimmedReason,
          'created_by': ownerId,
        },
    ];
    final insertedOverrides = await client
        .from('master_overrides')
        .insert(overrideRows)
        .select('id');
    final firstOverrideId = (insertedOverrides as List<dynamic>).isNotEmpty
        ? (insertedOverrides.first as Map<String, dynamic>)['id'] as String?
        : null;

    // 2. Toggle OFF all overlapping scheduled classes
    final affectedSlotIds = preview.affectedSlots.map((s) => s.slotId).toList();
    if (affectedSlotIds.isNotEmpty) {
      await client
          .from('scheduled_slots')
          .update({'is_toggled_off': true})
          .inFilter('id', affectedSlotIds);
    }

    // 3. Insert `OVERRIDE` block rows into `scheduled_slots` for each room × date
    final sOnly = DateTime(startDate.year, startDate.month, startDate.day);
    final eOnly = DateTime(endDate.year, endDate.month, endDate.day);
    final blockRows = <Map<String, dynamic>>[];

    for (DateTime d = sOnly; !d.isAfter(eOnly); d = d.add(const Duration(days: 1))) {
      final dStr = DateFormat('yyyy-MM-dd').format(d);
      for (final roomId in roomIds) {
        blockRows.add({
          'room_id': roomId,
          'slot_date': dStr,
          'start_time': startPg,
          'end_time': endPg,
          'source_type': 'OVERRIDE',
          'weekly_allotment_id': null,
          'course_or_purpose': trimmedReason,
          'section_id': null,
          'incharge_person_ids': [ownerId],
          'organizer_person_id': ownerId,
          'is_toggled_off': false,
        });
      }
    }
    if (blockRows.isNotEmpty) {
      await client.from('scheduled_slots').insert(blockRows);
    }

    // 4. Create `notifications` rows for every affected in-charge person
    final notifRows = <Map<String, dynamic>>[];
    for (final slot in preview.affectedSlots) {
      for (final personId in slot.inchargePersonIds) {
        notifRows.add({
          'person_id': personId,
          'title': 'Class Cancelled (Master Override)',
          'body':
              'Your class **${slot.subject}** in **${slot.roomLabel}** on **${slot.slotDate}** '
                  '(**${slot.timeRange}**) was **CANCELLED** due to: **$trimmedReason**.',
          'related_table': 'scheduled_slots',
          'related_id': slot.slotId,
          'is_read': false,
        });
      }
    }
    if (notifRows.isNotEmpty) {
      await client.from('notifications').insert(notifRows);
    }

    // 5. Log summary to `audit_logs`
    await client.from('audit_logs').insert({
      'actor_person_id': _hasRealPersonId(session) ? session.personId : null,
      'action_type': 'MASTER_OVERRIDE',
      'target_table': 'master_overrides',
      'target_id': firstOverrideId,
      'details': {
        'room_ids': roomIds,
        'start_date': startStr,
        'end_date': endStr,
        'start_time': startPg,
        'end_time': endPg,
        'reason': trimmedReason,
        'cancelled_classes': preview.cancelledClassCount,
        'notified_people': preview.uniquePersonCount,
      },
    });

    return preview;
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
}
