import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'powers.dart';

/// Temporary role presets for previewing power-based UI before Part 4 Auth.
enum PreviewRole { normal, cr, professor, admin }

class SessionState {
  final PreviewRole role;
  final String personId;
  final String displayName;
  final String email;
  final String phone;
  final String roleLabel;
  final String? crSectionLabel;
  final Set<String> powers;

  const SessionState({
    required this.role,
    required this.personId,
    required this.displayName,
    required this.email,
    required this.phone,
    required this.roleLabel,
    this.crSectionLabel,
    required this.powers,
  });

  bool hasPower(String power) => powers.contains(power);

  bool hasAnyPower(List<String> list) => list.any(powers.contains);

  factory SessionState.forRole(PreviewRole role) {
    switch (role) {
      case PreviewRole.normal:
        return const SessionState(
          role: PreviewRole.normal,
          personId: 'preview-normal-1',
          displayName: 'Aarav Patel',
          email: 'aarav.patel@students.vnit.ac.in',
          phone: '+91 98765 00001',
          roleLabel: 'Normal User (Student / Guard)',
          powers: {
            AppPowers.viewTodaySchedule,
            AppPowers.findAvailableRoom,
            AppPowers.manageMyClasses,
          },
        );
      case PreviewRole.cr:
        return const SessionState(
          role: PreviewRole.cr,
          personId: 'preview-cr-1',
          displayName: 'Rohan Deshmukh',
          email: 'rohan.cr@students.vnit.ac.in',
          phone: '+91 98765 00002',
          roleLabel: 'Class Representative (CR)',
          crSectionLabel: 'CSE · Year 2 · Sem 3 · Sec B',
          powers: {
            AppPowers.viewTodaySchedule,
            AppPowers.findAvailableRoom,
            AppPowers.manageMyClasses,
            AppPowers.requestSingleSlot,
            AppPowers.requestWeeklyTimetable,
          },
        );
      case PreviewRole.professor:
        return const SessionState(
          role: PreviewRole.professor,
          personId: 'preview-prof-1',
          displayName: 'Dr. S. Kulkarni',
          email: 'skulkarni@cse.vnit.ac.in',
          phone: '+91 98765 00003',
          roleLabel: 'Professor (CSE)',
          powers: {
            AppPowers.viewTodaySchedule,
            AppPowers.findAvailableRoom,
            AppPowers.manageMyClasses,
            AppPowers.requestSingleSlot,
          },
        );
      case PreviewRole.admin:
        return const SessionState(
          role: PreviewRole.admin,
          personId: 'preview-admin-1',
          displayName: 'CRC Office Admin',
          email: 'crc.admin@vnit.ac.in',
          phone: '+91 712 280 1000',
          roleLabel: 'Admin / Approver',
          powers: {
            AppPowers.viewTodaySchedule,
            AppPowers.findAvailableRoom,
            AppPowers.manageMyClasses,
            AppPowers.requestSingleSlot,
            AppPowers.requestWeeklyTimetable,
            AppPowers.approveRequests,
            AppPowers.directAllot,
            AppPowers.masterOverride,
            AppPowers.adminDeleteMaintenance,
          },
        );
    }
  }
}

class SessionNotifier extends Notifier<SessionState> {
  @override
  SessionState build() => SessionState.forRole(PreviewRole.normal);

  void switchPreviewRole(PreviewRole role) {
    state = SessionState.forRole(role);
  }
}

final sessionProvider =
    NotifierProvider<SessionNotifier, SessionState>(SessionNotifier.new);
