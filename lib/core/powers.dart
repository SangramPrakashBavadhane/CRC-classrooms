/// Exact descriptive power names matching the `public.powers` table in Supabase.
class AppPowers {
  static const String canRequestSingleSlot = 'can_request_single_slot'; // 1
  static const String canApproveRequests = 'can_approve_requests'; // 2
  static const String canDirectAllot = 'can_direct_allot'; // 3
  static const String canRequestWeeklyTt = 'can_request_weekly_tt'; // 4
  static const String canUploadWeeklyTt = 'can_upload_weekly_tt'; // 5
  static const String canToggleOwnAllotment = 'can_toggle_own_allotment'; // 6
  static const String canMasterOverride = 'can_master_override'; // 7
  static const String canViewOrganizerDetails =
      'can_view_organizer_details'; // 8
  static const String canDeleteAllotment = 'can_delete_allotment'; // 9

  /// Maps DB numeric ID -> power_name so profile `power_ids` resolve cleanly.
  static const Map<int, String> idToName = {
    1: canRequestSingleSlot,
    2: canApproveRequests,
    3: canDirectAllot,
    4: canRequestWeeklyTt,
    5: canUploadWeeklyTt,
    6: canToggleOwnAllotment,
    7: canMasterOverride,
    8: canViewOrganizerDetails,
    9: canDeleteAllotment,
  };
}
