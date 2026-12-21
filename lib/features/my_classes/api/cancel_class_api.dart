import 'package:intl/intl.dart';

import '../../../core/powers.dart';
import '../../../core/session_provider.dart';
import '../../../core/supabase_config.dart';
import '../../rooms/api/rooms_with_date_and_building.dart';

/// Backend API 2 for My Classes:
/// Performs one-way class cancellation (`scheduled_slots.is_toggled_off = true`)
/// so the room immediately becomes free in View Schedule & Find Available Rooms.
class CancelClassApi {
  static Future<void> cancelClass({
    required SessionState session,
    required String slotId,
  }) async {
    if (!session.hasPower(AppPowers.manageMyClasses)) {
      throw Exception('Permission denied: manage_my_classes power required.');
    }
    if (session.personId == 'guest' || session.personId.isEmpty) {
      throw Exception('Please log in with a personal account to cancel classes.');
    }

    final client = SupabaseConfig.client;

    // 1. Re-fetch latest row state before updating (protects against stale UI / co-incharges)
    final row = await client
        .from('scheduled_slots')
        .select(
          'id, slot_date, end_time, source_type, incharge_person_ids, is_toggled_off',
        )
        .eq('id', slotId)
        .single();

    final inchargeIds = (row['incharge_person_ids'] as List<dynamic>? ?? [])
        .cast<String>();
    if (!inchargeIds.contains(session.personId)) {
      throw Exception('Only an assigned in-charge can cancel this class.');
    }

    if ((row['source_type'] as String?) == 'OVERRIDE') {
      throw Exception('Master Override blocks cannot be cancelled here.');
    }

    if ((row['is_toggled_off'] as bool?) == true) {
      throw Exception('This class was already cancelled.');
    }

    final nowIst = currentIstNow();
    final todayStr = DateFormat('yyyy-MM-dd').format(
      DateTime(nowIst.year, nowIst.month, nowIst.day),
    );
    final slotDate = row['slot_date'] as String;
    final endMin = _toMinutes((row['end_time'] as String?) ?? '00:00:00');
    final nowMin = nowIst.hour * 60 + nowIst.minute;

    if (slotDate.compareTo(todayStr) < 0 ||
        (slotDate == todayStr && nowMin >= endMin)) {
      throw Exception('Cannot cancel a class whose time has already ended.');
    }

    // 2. One-way toggle OFF
    await client
        .from('scheduled_slots')
        .update({'is_toggled_off': true})
        .eq('id', slotId);
  }

  static int _toMinutes(String pgTime) {
    final parts = pgTime.split(':');
    final h = int.tryParse(parts[0]) ?? 0;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return h * 60 + m;
  }
}
