import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import '../../shared/repositories/user_repository.dart';

class FcmService {
  FcmService(this._userRepository);

  final UserRepository _userRepository;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  Future<void> initialize(String uid) async {
    try {
      // 1. Request permission
      final settings = await _messaging.requestPermission(
        alert: true,
        announcement: false,
        badge: true,
        carPlay: false,
        criticalAlert: false,
        provisional: false,
        sound: true,
      );

      debugPrint('FCM Authorization status: ${settings.authorizationStatus}');

      if (settings.authorizationStatus == AuthorizationStatus.authorized ||
          settings.authorizationStatus == AuthorizationStatus.provisional) {
        // 2. Get the token
        final token = await _messaging.getToken();
        if (token != null) {
          debugPrint('FCM Token: $token');
          await _userRepository.addFcmToken(uid, token);
        }

        // 3. Listen to token refresh
        _messaging.onTokenRefresh.listen((newToken) {
          _userRepository.addFcmToken(uid, newToken);
        });
      }
    } catch (e) {
      debugPrint('Error initializing FCM: $e');
    }
  }
}
