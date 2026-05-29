import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../../core/services/fcm_service.dart';
import '../../../shared/models/yepster_user.dart';
import '../../../shared/repositories/user_repository.dart';
import '../data/auth_repository.dart';

final firebaseAuthProvider = Provider<FirebaseAuth>((ref) {
  return FirebaseAuth.instance;
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepository(ref.watch(firebaseAuthProvider));
});

final userRepositoryProvider = Provider<UserRepository>((ref) {
  return UserRepository();
});

final fcmServiceProvider = Provider<FcmService>((ref) {
  return FcmService(ref.watch(userRepositoryProvider));
});

final authStateChangesProvider = StreamProvider<User?>((ref) {
  return ref.watch(firebaseAuthProvider).authStateChanges();
});

final currentYepsterUserProvider = StreamProvider<YepsterUser?>((ref) async* {
  final authUser = ref.watch(authStateChangesProvider).value;
  if (authUser == null) {
    yield null;
    return;
  }
  yield* ref.watch(userRepositoryProvider).watchUser(authUser.uid);
});

class WelcomeNotifier extends Notifier<bool> {
  static const _storage = FlutterSecureStorage();

  @override
  bool build() {
    _load();
    return false; // Default while loading to avoid flashing login screen
  }

  Future<void> _load() async {
    try {
      final seen = await _storage.read(key: 'welcome_seen');
      state = seen == 'true';
    } catch (_) {
      state = true;
    }
  }

  Future<void> setFinished() async {
    try {
      await _storage.write(key: 'welcome_seen', value: 'true');
      state = true;
    } catch (_) {}
  }
}

final welcomeFinishedProvider = NotifierProvider<WelcomeNotifier, bool>(WelcomeNotifier.new);
