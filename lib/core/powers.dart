/// Exact descriptive power names matching `public.powers` in Supabase.
class AppPowers {
  static const String viewTodaySchedule = 'view_today_schedule'; // 1
  static const String findAvailableRoom = 'find_available_room'; // 2
  static const String manageMyClasses = 'manage_my_classes'; // 3
  static const String requestSingleSlot = 'request_single_slot'; // 4
  static const String requestWeeklyTimetable = 'request_weekly_timetable'; // 5
  static const String approveRequests = 'approve_requests'; // 6
  static const String directAllot = 'direct_allot'; // 7
  static const String masterOverride = 'master_override'; // 8
  static const String adminDeleteMaintenance = 'admin_delete_maintenance'; // 9

  /// Maps DB numeric ID -> power_name so profile `power_ids` resolve cleanly.
  static const Map<int, String> idToName = {
    1: viewTodaySchedule,
    2: findAvailableRoom,
    3: manageMyClasses,
    4: requestSingleSlot,
    5: requestWeeklyTimetable,
    6: approveRequests,
    7: directAllot,
    8: masterOverride,
    9: adminDeleteMaintenance,
  };

  /// Human-readable label for Profile screen & debugging.
  static const Map<String, String> labels = {
    viewTodaySchedule: 'Today\'s Schedule',
    findAvailableRoom: 'Find a Room',
    manageMyClasses: 'My Classes',
    requestSingleSlot: 'Request Single Slot',
    requestWeeklyTimetable: 'Weekly Timetable',
    approveRequests: 'Approvals Inbox',
    directAllot: 'Direct Allotment',
    masterOverride: 'Master Override',
    adminDeleteMaintenance: 'Delete & Maintenance',
  };
}
