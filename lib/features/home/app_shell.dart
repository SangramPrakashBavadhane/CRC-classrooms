import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/session_provider.dart';
import '../profile/profile_screen.dart';
import 'home_screen.dart';

/// Shared navigation shell: bottom bar always has ONLY Home and Profile.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);

    return Scaffold(
      appBar: AppBar(
        title: Text(_tabIndex == 0 ? 'CRC Smart Classroom' : 'Profile'),
        actions: [
          // Temporary role switcher for Part 3 Rough UI preview
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<PreviewRole>(
                value: session.role,
                dropdownColor: Theme.of(context).appBarTheme.backgroundColor,
                iconEnabledColor: Colors.white,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                onChanged: (role) {
                  if (role != null) {
                    ref.read(sessionProvider.notifier).switchPreviewRole(role);
                  }
                },
                items: const [
                  DropdownMenuItem(value: PreviewRole.normal, child: Text('Normal')),
                  DropdownMenuItem(value: PreviewRole.cr, child: Text('CR')),
                  DropdownMenuItem(value: PreviewRole.professor, child: Text('Prof')),
                  DropdownMenuItem(value: PreviewRole.admin, child: Text('Admin')),
                ],
              ),
            ),
          ),
        ],
      ),
      body: _tabIndex == 0 ? const HomeScreen() : const ProfileScreen(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
