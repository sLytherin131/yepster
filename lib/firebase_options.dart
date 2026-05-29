// Generated from android/app/google-services.json - project yepster-6dd70
// ignore_for_file: lines_longer_than_80_chars, avoid_classes_with_only_static_members
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA1OyjgXbsRpkZ0JrGDg55xhmb5Y581Wfg',
    appId: '1:1047732261781:web:5ec9ec52b367a38e1c1c9c',
    messagingSenderId: '1047732261781',
    projectId: 'yepster-6dd70',
    authDomain: 'yepster-6dd70.firebaseapp.com',
    storageBucket: 'yepster-6dd70.firebasestorage.app',
  );

  /// Desktop Windows uses the Firebase Web app configuration.
  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyA1OyjgXbsRpkZ0JrGDg55xhmb5Y581Wfg',
    appId: '1:1047732261781:web:5ec9ec52b367a38e1c1c9c',
    messagingSenderId: '1047732261781',
    projectId: 'yepster-6dd70',
    authDomain: 'yepster-6dd70.firebaseapp.com',
    storageBucket: 'yepster-6dd70.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA1OyjgXbsRpkZ0JrGDg55xhmb5Y581Wfg',
    appId: '1:1047732261781:android:9159f9db7d73cdaa1c1c9c',
    messagingSenderId: '1047732261781',
    projectId: 'yepster-6dd70',
    storageBucket: 'yepster-6dd70.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyA1OyjgXbsRpkZ0JrGDg55xhmb5Y581Wfg',
    appId: '1:1047732261781:ios:a8661c58e1b96eed1c1c9c',
    messagingSenderId: '1047732261781',
    projectId: 'yepster-6dd70',
    storageBucket: 'yepster-6dd70.firebasestorage.app',
    iosBundleId: 'com.yepster.app',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyA1OyjgXbsRpkZ0JrGDg55xhmb5Y581Wfg',
    appId: '1:1047732261781:ios:a8661c58e1b96eed1c1c9c',
    messagingSenderId: '1047732261781',
    projectId: 'yepster-6dd70',
    storageBucket: 'yepster-6dd70.firebasestorage.app',
    iosBundleId: 'com.yepster.app',
  );
}