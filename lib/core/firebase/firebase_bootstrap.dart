import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../../firebase_options.dart';

/// True when Firebase was not linked via FlutterFire (placeholder config).
bool get isFirebasePlaceholder =>
    DefaultFirebaseOptions.android.apiKey == 'REPLACE_ME';

/// Host for Firebase emulators (Android emulator → host machine).
String get _emulatorHost {
  if (kIsWeb) {
    return 'localhost';
  }
  if (defaultTargetPlatform == TargetPlatform.android) {
    return '10.0.2.2';
  }
  return 'localhost';
}

/// Initialize Firebase; use emulators in debug when config is still placeholder.
Future<void> bootstrapFirebase() async {
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  const useEmulator = bool.fromEnvironment('USE_FIREBASE_EMULATOR');
  if (!kDebugMode || (!useEmulator && !isFirebasePlaceholder)) {
    return;
  }

  final host = _emulatorHost;
  await FirebaseAuth.instance.useAuthEmulator(host, 9099);
  FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
  FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
}
