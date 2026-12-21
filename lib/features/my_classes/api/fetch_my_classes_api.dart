import 'package:intl/intl.dart';

import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../auth/api/position_request_api.dart';
import '../../rooms/api/rooms_with_date_and_building.dart';
import '../my_class_card.dart';

/// Backend API 1 for My Classes:
/// Fetches `scheduled_slots` for a selected date where the logged-in user
/// is included in `incharge_person_ids UUID[]`, sorted chronologically.
class FetchMyClassesApi {
  static Future<List<MyClassItem>> fetchForDate({
    required SessionState session,
    required DateTime selectedDate,
  }) async {
    if (!session.hasPower(AppPowers.manageMyClasses)) {
      throw Exception('Permission denied: manage_my_classes power required.');
    }

    // Guests do not have a person row in `public.persons`.
    if (session.personId == 'guest' || session.personId.isEmpty) {
      return const [];
    }

    final todayIst = currentIstDate();
    final maxDate = todayIst.add(const Duration(days: 6));
    final dateOnly = DateTime(
      selectedDate.year,
      selectedDate.month,
      selectedDate.day,
    );
    if (dateOnly.isBefore(todayIst) || dateOnly.isAfter(maxDate)) {
      throw Exception('Date must be within the 7-day schedule window.');
    }

    final dateStr = DateFormat('yyyy-MM-dd').format(dateOnly);
    final client = SupabaseConfig.client;

    final res = await Future.wait<dynamic>(<Future<dynamic>>[
      client
          .from('scheduled_slots')
          .select()
          .eq('slot_date', dateStr)
          .neq('source_type', 'OVERRIDE')
          .contains('incharge_person_ids', [session.personId])
          .order('start_time', ascending: true),
      client.from('rooms').select('id, building, room_code'),
      client.from('persons').select('id, full_name'),
      PositionRequestApi.fetchLookups(),
    ]);

    final slotRows = (res[0] as List<dynamic>).cast<Map<String, dynamic>>();
    final roomRows = (res[1] as List<dynamic>).cast<Map<String, dynamic>>();
    final personRows = (res[2] as List<dynamic>).cast<Map<String, dynamic>>();
    final lookups = res[3] as PositionFormLookups;

    final roomById = {for (final r in roomRows) r['id'] as String: r};
    final personById = {
      for (final p in personRows) p['id'] as String: p['full_name'] as String,
    };
    final secById = {for (final s in lookups.sections) s.id: s.label};

    final items = slotRows.map((row) {
      final room = roomById[row['room_id']];
      final roomLabel =
          room == null ? '-' : '${room['building']} ${room['room_code']}';
      final sRaw = (row['start_time'] as String?) ?? '00:00:00';
      final eRaw = (row['end_time'] as String?) ?? '00:00:00';
      final sMin = _toMinutes(sRaw);
      final eMin = _toMinutes(eRaw);

      final inchargeIds = (row['incharge_person_ids'] as List<dynamic>? ?? [])
          .cast<String>();
      final inchargeLabel = inchargeIds.map((id) {
        if (id == session.personId) return 'You';
        return personById[id] ?? 'Unknown';
      }).join(', ');

      return MyClassItem(
        slotId: row['id'] as String,
        courseOrSubject:
            (row['course_or_purpose'] as String?) ?? 'Scheduled Class',
        roomLabel: roomLabel,
        sectionLabel: secById[row['section_id']] ?? 'General / No Section',
        sourceType: (row['source_type'] as String?) ?? 'WEEKLY',
        slotDate: (row['slot_date'] as String?) ?? dateStr,
        startMinutes: sMin,
        endMinutes: eMin,
        timeRange: '${_hm(sRaw)}–${_hm(eRaw)}',
        inchargeLabel: inchargeLabel.isEmpty ? 'You' : inchargeLabel,
        isToggledOff: (row['is_toggled_off'] as bool?) ?? false,
      );
    }).toList();

    items.sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    return items;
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
