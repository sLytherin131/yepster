import 'dart:ui'; // Ditambahkan untuk PlatformDispatcher

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/firebase/firebase_bootstrap.dart';
import 'core/supabase/supabase_bootstrap.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // 1. TANGKAP ERROR UI / WIDGET FLUTTER
  FlutterError.onError = (FlutterErrorDetails details) {
    FlutterError.presentError(details);
    debugPrint('🔴 [FLUTTER ERROR]: ${details.exception}');
    debugPrint('🔴 [STACKTRACE]: ${details.stack}');
  };

  // 2. TANGKAP ERROR DART / ASYNC (BACKGROUND)
  PlatformDispatcher.instance.onError = (error, stack) {
    debugPrint('🔴 [DART ASYNC ERROR]: $error');
    debugPrint('🔴 [STACKTRACE]: $stack');
    return true; // Return true agar aplikasi tidak crash seketika
  };

  await bootstrapFirebase();

  // 3. Panggil Supabase dengan log tambahan
  try {
    await bootstrapSupabase();
    debugPrint('🟢 [SUPABASE BOOTSTRAP]: Berhasil dijalankan!');
  } catch (e) {
    debugPrint('🔴 [SUPABASE BOOTSTRAP ERROR]: $e');
  }

  runApp(
    const ProviderScope(
      child: YepsterApp(),
    ),
  );
}
