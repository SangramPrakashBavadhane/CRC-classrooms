import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/app_theme.dart';
import 'core/session_provider.dart';
import 'core/supabase_config.dart';
import 'features/auth/connection_check_screen.dart';
import 'features/auth/login_page.dart';
import 'features/home/app_shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  SessionState? savedSession;
  try {
    await SupabaseConfig.initialize();
    savedSession = await SessionNotifier.loadSavedSession();
  } catch (e) {
    initError = 'Startup error: $e';
  }

  runApp(
    ProviderScope(
      overrides: [
        if (savedSession != null)
          sessionProvider.overrideWith(() => SessionNotifier(savedSession!)),
      ],
      child: CrcApp(
        initError: initError,
        hasSavedSession: savedSession != null,
      ),
    ),
  );
}

class CrcApp extends ConsumerStatefulWidget {
  const CrcApp({
    super.key,
    this.initError,
    this.hasSavedSession = false,
  });

  final String? initError;
  final bool hasSavedSession;

  @override
  ConsumerState<CrcApp> createState() => _CrcAppState();
}

class _CrcAppState extends ConsumerState<CrcApp> {
  @override
  void initState() {
    super.initState();
    if (widget.initError == null && widget.hasSavedSession) {
      // Refresh live `power_ids` and approval status in the background.
      Future.microtask(
        () => ref.read(sessionProvider.notifier).refreshPowersFromDb(),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = ref.watch(sessionProvider);

    return MaterialApp(
      title: 'CRC Smart Classroom',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: widget.initError != null
          ? ConnectionCheckScreen(initError: widget.initError)
          : session.isLoggedIn
              ? const AppShell()
              : const LoginPage(),
    );
  }
}
