import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/supabase_config.dart';
import 'features/auth/connection_check_screen.dart';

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
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF1E3A5F),
      ),
      home: ConnectionCheckScreen(initError: initError),
    );
  }
}
