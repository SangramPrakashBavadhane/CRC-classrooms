/// Exact 14 descriptive powers matching `public.powers` (IDs 1..14).
class AppPowers {
  static const String viewSchedule = 'view_schedule'; // 1
  static const String findAvailableRooms = 'find_available_rooms'; // 2
  static const String approvalPage = 'approval_page'; // 3
  static const String myRequests = 'my_requests'; // 4
  static const String requestSingleSlot = 'request_single_slot'; // 5
  static const String requestWeeklyTimetable = 'request_weekly_timetable'; // 6
  static const String requestForPosition = 'request_for_position'; // 7
  static const String manageMyClasses = 'manage_my_classes'; // 8
  static const String directAllot = 'direct_allot'; // 9
  static const String masterOverride = 'master_override'; // 10
  static const String roomMaintenance = 'room_maintenance'; // 11
  static const String viewSlotDetails = 'view_slot_details'; // 12
  static const String changeEmail = 'change_email'; // 13
  static const String changeAccessCode = 'change_access_code'; // 14

  /// Maps DB numeric ID -> power_name so profile `power_ids` resolve cleanly.
  static const Map<int, String> idToName = {
    1: viewSchedule,
    2: findAvailableRooms,
    3: approvalPage,
    4: myRequests,
    5: requestSingleSlot,
    6: requestWeeklyTimetable,
    7: requestForPosition,
    8: manageMyClasses,
    9: directAllot,
    10: masterOverride,
    11: roomMaintenance,
    12: viewSlotDetails,
    13: changeEmail,
    14: changeAccessCode,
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
    manageMyClasses: 'My Classes',
    directAllot: 'Direct Allotment',
    masterOverride: 'Master Override',
    roomMaintenance: 'Room Maintenance',
    viewSlotDetails: 'View Slot Details',
    changeEmail: 'Change Email',
    changeAccessCode: 'Change Access Code',
  };
}
