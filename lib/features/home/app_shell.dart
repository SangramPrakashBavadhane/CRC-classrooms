import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session_provider.dart';
import '../profile/profile_screen.dart';
import 'home_screen.dart';
import 'sections/home_side_drawer.dart';

/// Shared navigation shell (no bottom bar):
/// - Home is reached via Profile's back arrow or phone Back button.
/// - Profile is reached via the Profile icon in Home's top floating bar.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);

    return PopScope(
      canPop: _tabIndex == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _tabIndex != 0) {
          setState(() => _tabIndex = 0);
        }
      },
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _tabIndex == 0 ? const HomeSideDrawer() : null,
        appBar: _tabIndex == 0
            ? null
            : AppBar(
                leading: IconButton(
                  tooltip: 'Back to Home',
                  icon: const Icon(Icons.arrow_back),
                  onPressed: () => setState(() => _tabIndex = 0),
                ),
                title: const Text('Profile'),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: Chip(
                      label: Text(session.roleLabel),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
        body: _tabIndex == 0
            ? HomeScreen(
                onOpenMenu: () => _scaffoldKey.currentState?.openDrawer(),
                onOpenProfileTab: () => setState(() => _tabIndex = 1),
              )
            : const ProfileScreen(),
      ),
    );
  }
}
