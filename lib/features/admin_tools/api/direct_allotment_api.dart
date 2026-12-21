import 'package:intl/intl.dart';

import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../requests/api/request_api.dart';
import '../../rooms/api/find_appropriate_rooms.dart';
import '../../rooms/api/rooms_with_date_and_building.dart';

/// Backend API for Option 9: Direct Allotment (Single & Weekly) + Audit Log.
class DirectAllotmentApi {
  static Future<RequestFormLookups> fetchLookups(SessionState session) =>
      RequestApi.fetchFormLookups(session);

  static bool _hasRealPersonId(SessionState session) =>
      session.personId.isNotEmpty && session.personId != 'guest';

  static List<String> _resolveIncharges({
    required SessionState session,
    required List<String> selectedIds,
  }) {
    final cleaned = <String>{
      ...selectedIds.where((id) => id.isNotEmpty && id != 'guest'),
    }.toList();

    if (cleaned.isEmpty && _hasRealPersonId(session)) {
      cleaned.add(session.personId);
    }

    if (cleaned.isEmpty) {
      throw Exception('Select at least one in-charge person.');
    }
    return cleaned;
  }

  /// Direct Single-Slot Allotment:
  /// Checks room maintenance + `scheduled_slots` overlap, inserts directly
  /// into `scheduled_slots` (`SINGLE`), and logs into `audit_logs`.
  static Future<String> allotSingle({
    required SessionState session,
    required String roomId,
    required DateTime targetDate,
    required int fromMinutes,
    required int toMinutes,
    required String purpose,
    String? sectionId,
    required List<String> inchargeIds,
  }) async {
    if (!session.hasPower(AppPowers.directAllot)) {
      throw Exception('Permission denied: direct_allot power required.');
    }
    if (purpose.trim().isEmpty) {
      throw Exception('Purpose / subject is required.');
    }

    final todayIst = currentIstDate();
    final maxDate = todayIst.add(const Duration(days: 6));
    final dateOnly = DateTime(targetDate.year, targetDate.month, targetDate.day);
    if (dateOnly.isBefore(todayIst) || dateOnly.isAfter(maxDate)) {
      throw Exception(
        'Date must be within ${DateFormat('d MMM').format(todayIst)} '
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

    final resolvedIncharges = _resolveIncharges(
      session: session,
      selectedIds: inchargeIds,
    );
    final organizerId =
        _hasRealPersonId(session) ? session.personId : resolvedIncharges.first;

    final dateStr = DateFormat('yyyy-MM-dd').format(dateOnly);
    final client = SupabaseConfig.client;

    // 1. Check room is active
    final roomRow = await client
        .from('rooms')
        .select('building, room_code, is_active_permanent')
        .eq('id', roomId)
        .single();
    if ((roomRow['is_active_permanent'] as bool?) == false) {
      throw Exception(
        'Room ${roomRow['building']} ${roomRow['room_code']} is under maintenance.',
      );
    }

    // 2. Check overlap in `scheduled_slots` (WEEKLY / SINGLE / OVERRIDE)
    final existing = await client
        .from('scheduled_slots')
        .select('start_time, end_time, source_type')
        .eq('room_id', roomId)
        .eq('slot_date', dateStr)
        .eq('is_toggled_off', false);

    for (final s in (existing as List<dynamic>)) {
      final sStart = _toMinutes(s['start_time'] as String);
      final sEnd = _toMinutes(s['end_time'] as String);
      if (sStart < toMinutes && sEnd > fromMinutes) {
        throw Exception(
          'Conflict: ${roomRow['building']} ${roomRow['room_code']} is already '
          'occupied/blocked on $dateStr (${_hm(s['start_time'] as String)}–'
          '${_hm(s['end_time'] as String)}).',
        );
      }
    }

    final startPg = '${formatMinutesHm(fromMinutes)}:00';
    final endPg = _pgTime(toMinutes);

    // 3. Insert directly into `scheduled_slots`
    final inserted = await client
        .from('scheduled_slots')
        .insert({
          'room_id': roomId,
          'slot_date': dateStr,
          'start_time': startPg,
          'end_time': endPg,
          'source_type': 'SINGLE',
          'weekly_allotment_id': null,
          'course_or_purpose': purpose.trim(),
          'section_id':
              (sectionId == null || sectionId.isEmpty) ? null : sectionId,
          'incharge_person_ids': resolvedIncharges,
          'organizer_person_id': organizerId,
          'is_toggled_off': false,
        })
        .select('id')
        .single();

    final slotId = inserted['id'] as String;

    // 4. Write audit log
    await client.from('audit_logs').insert({
      'actor_person_id': _hasRealPersonId(session) ? session.personId : null,
      'action_type': 'DIRECT_ALLOT',
      'target_table': 'scheduled_slots',
      'target_id': slotId,
      'details': {
        'mode': 'SINGLE',
        'room_id': roomId,
        'room_label': '${roomRow['building']} ${roomRow['room_code']}',
        'slot_date': dateStr,
        'start_time': startPg,
        'end_time': endPg,
        'purpose': purpose.trim(),
        'section_id':
            (sectionId == null || sectionId.isEmpty) ? null : sectionId,
        'incharge_person_ids': resolvedIncharges,
      },
    });

    return slotId;
  }

  /// Direct Weekly Allotment:
  /// Checks room maintenance + active `weekly_allotments` overlap,
  /// inserts ONLY into `weekly_allotments` (takes effect on future Day +7 rollover),
  /// and logs into `audit_logs`.
  static Future<String> allotWeekly({
    required SessionState session,
    required String roomId,
    required String sectionId,
    required int dayOfWeek,
    required int fromHour,
    required int toHour,
    required String courseOrSubject,
    required List<String> inchargeIds,
  }) async {
    if (!session.hasPower(AppPowers.directAllot)) {
      throw Exception('Permission denied: direct_allot power required.');
    }
    if (sectionId.isEmpty) {
      throw Exception('Section is required for a weekly allotment.');
    }
    if (courseOrSubject.trim().isEmpty) {
      throw Exception('Course / subject is required.');
    }
    if (dayOfWeek < 1 || dayOfWeek > 7) {
      throw Exception('Day of week must be between 1 (Mon) and 7 (Sun).');
    }
    if (fromHour < 0 || toHour > 24 || toHour <= fromHour) {
      throw Exception('Select a valid full-hour time window.');
    }

    final resolvedIncharges = _resolveIncharges(
      session: session,
      selectedIds: inchargeIds,
    );
    final createdBy =
        _hasRealPersonId(session) ? session.personId : resolvedIncharges.first;

    final client = SupabaseConfig.client;

    // 1. Check room is active
    final roomRow = await client
        .from('rooms')
        .select('building, room_code, is_active_permanent')
        .eq('id', roomId)
        .single();
    if ((roomRow['is_active_permanent'] as bool?) == false) {
      throw Exception(
        'Room ${roomRow['building']} ${roomRow['room_code']} is under maintenance.',
      );
    }

    // 2. Check overlap in active `weekly_allotments`
    final sMin = fromHour * 60;
    final eMin = toHour * 60;
    final existing = await client
        .from('weekly_allotments')
        .select('start_time, end_time')
        .eq('room_id', roomId)
        .eq('day_of_week', dayOfWeek)
        .eq('is_active', true);

    for (final w in (existing as List<dynamic>)) {
      final wStart = _toMinutes(w['start_time'] as String);
      final wEnd = _toMinutes(w['end_time'] as String);
      if (wStart < eMin && wEnd > sMin) {
        throw Exception(
          'Conflict: ${roomRow['building']} ${roomRow['room_code']} already has '
          'an active weekly class on day $dayOfWeek '
          '(${_hm(w['start_time'] as String)}–${_hm(w['end_time'] as String)}).',
        );
      }
    }

    final startPg = '${fromHour.toString().padLeft(2, '0')}:00:00';
    final endPg =
        toHour >= 24 ? '23:59:00' : '${toHour.toString().padLeft(2, '0')}:00:00';

    // 3. Insert ONLY into `weekly_allotments`
    final inserted = await client
        .from('weekly_allotments')
        .insert({
          'room_id': roomId,
          'day_of_week': dayOfWeek,
          'start_time': startPg,
          'end_time': endPg,
          'course_or_subject': courseOrSubject.trim(),
          'section_id': sectionId,
          'incharge_person_ids': resolvedIncharges,
          'is_active': true,
          'created_by': createdBy,
        })
        .select('id')
        .single();

    final allotmentId = inserted['id'] as String;

    // 4. Write audit log
    await client.from('audit_logs').insert({
      'actor_person_id': _hasRealPersonId(session) ? session.personId : null,
      'action_type': 'DIRECT_ALLOT',
      'target_table': 'weekly_allotments',
      'target_id': allotmentId,
      'details': {
        'mode': 'WEEKLY',
        'room_id': roomId,
        'room_label': '${roomRow['building']} ${roomRow['room_code']}',
        'day_of_week': dayOfWeek,
        'start_time': startPg,
        'end_time': endPg,
        'course_or_subject': courseOrSubject.trim(),
        'section_id': sectionId,
        'incharge_person_ids': resolvedIncharges,
      },
    });

    return allotmentId;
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
