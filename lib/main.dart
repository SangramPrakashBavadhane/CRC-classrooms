import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/app_theme.dart';
import 'core/supabase_config.dart';
import 'features/auth/connection_check_screen.dart';
import 'features/auth/login_page.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  String? initError;
  try {
    await SupabaseConfig.initialize();
  } catch (e) {
    initError = 'Startup error: $e';
  }

  runApp(
    ProviderScope(
      child: CrcApp(initError: initError),
    ),
  );
}

class CrcApp extends StatelessWidget {
  const CrcApp({super.key, this.initError});

  final String? initError;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CRC Smart Classroom',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme(),
      home: initError != null
          ? ConnectionCheckScreen(initError: initError)
          : const LoginPage(),
    );
  }
}
