/// Represents one classroom row from `public.rooms`.
class Room {
  final String id;
  final String roomCode;
  final int floorNumber;
  final String building;
  final int capacity;
  final bool isActivePermanent;
  final String? maintenanceNote;

  const Room({
    required this.id,
    required this.roomCode,
    required this.floorNumber,
    required this.building,
    required this.capacity,
    required this.isActivePermanent,
    this.maintenanceNote,
  });

  factory Room.fromJson(Map<String, dynamic> json) {
    return Room(
      id: json['id'] as String,
      roomCode: json['room_code'] as String,
      floorNumber: (json['floor_number'] as num).toInt(),
      building: (json['building'] as String?) ?? 'CRC',
      capacity: (json['capacity'] as num).toInt(),
      isActivePermanent: (json['is_active_permanent'] as bool?) ?? true,
      maintenanceNote: json['maintenance_note'] as String?,
    );
  }
}
