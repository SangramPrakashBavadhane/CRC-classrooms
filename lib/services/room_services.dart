import '../core/supabase_config.dart';
import '../models/room.dart';

/// Handles all room-related queries against Supabase.
class RoomService {
  Future<List<Room>> fetchAllRooms() async {
    final rows = await SupabaseConfig.client
        .from('rooms')
        .select()
        .order('floor_number', ascending: true)
        .order('room_code', ascending: true);

    return (rows as List<dynamic>)
        .map((row) => Room.fromJson(row as Map<String, dynamic>))
        .toList();
  }
}
