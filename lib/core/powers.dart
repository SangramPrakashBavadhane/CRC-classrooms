/// Exact 7 descriptive powers matching `public.powers` (IDs 1..7) and Home tiles.
class AppPowers {
  static const String viewSchedule = 'view_schedule'; // 1
  static const String findAvailableRooms = 'find_available_rooms'; // 2
  static const String approvalPage = 'approval_page'; // 3
  static const String myRequests = 'my_requests'; // 4
  static const String requestSingleSlot = 'request_single_slot'; // 5
  static const String requestWeeklyTimetable = 'request_weekly_timetable'; // 6
  static const String requestForPosition = 'request_for_position'; // 7

  /// Maps DB numeric ID -> power_name so profile `power_ids` resolve cleanly.
  static const Map<int, String> idToName = {
    1: viewSchedule,
    2: findAvailableRooms,
    3: approvalPage,
    4: myRequests,
    5: requestSingleSlot,
    6: requestWeeklyTimetable,
    7: requestForPosition,
  };

  /// Human-readable label for Profile screen.
  static const Map<String, String> labels = {
    viewSchedule: 'View Schedule',
    findAvailableRooms: 'Find Available Rooms',
    approvalPage: 'Approval Page',
    myRequests: 'Requests Page',
    requestSingleSlot: 'Request Single Slot',
    requestWeeklyTimetable: 'Request Weekly Timetable',
    requestForPosition: 'Request for Position',
  };
}
