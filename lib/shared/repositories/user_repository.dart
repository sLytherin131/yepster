import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/constants/username_constants.dart';
import '../../core/supabase/supabase_bootstrap.dart';
import '../../core/supabase/supabase_config.dart';
import '../../core/supabase/supabase_storage_paths.dart';
import '../models/yepster_user.dart';

class UserRepository {
  UserRepository({
    FirebaseFirestore? firestore,
    SupabaseClient? supabase,
  })  : _firestore = firestore ?? FirebaseFirestore.instance,
        _supabase = supabase;

  final FirebaseFirestore _firestore;
  final SupabaseClient? _supabase;

  String get _mediaBucket => SupabaseConfig.storageBucket;

  SupabaseClient get _storageClient => _supabase ?? Supabase.instance.client;

  CollectionReference<Map<String, dynamic>> get _users =>
      _firestore.collection('users');

  CollectionReference<Map<String, dynamic>> get _usernames =>
      _firestore.collection('usernames');

  Stream<YepsterUser?> watchUser(String uid) {
    return _users.doc(uid).snapshots().map((doc) {
      if (!doc.exists) {
        return null;
      }
      return YepsterUser.fromFirestore(doc);
    });
  }

  Future<YepsterUser?> getUser(String uid) async {
    final doc = await _users.doc(uid).get();
    if (!doc.exists) {
      return null;
    }
    return YepsterUser.fromFirestore(doc);
  }

  Future<YepsterUser?> findByUsername(String rawUsername) async {
    final username = UsernameConstants.normalize(rawUsername);
    final handle = await _usernames.doc(username).get();
    if (!handle.exists) {
      return null;
    }
    final uid = handle.data()?['userId'] as String?;
    if (uid == null) {
      return null;
    }
    return getUser(uid);
  }

  /// Search users by username prefix.
  /// Only returns users who have completed their profile AND verified their email.
  Future<List<YepsterUser>> searchByUsernamePrefix(String query) async {
    final normalized = UsernameConstants.normalize(query);
    if (normalized.length < 2) {
      return [];
    }
    final end = '$normalized\uf8ff';
    final snapshot = await _users
        .where('profileComplete', isEqualTo: true)
        .where('emailVerified', isEqualTo: true)
        .where('username', isGreaterThanOrEqualTo: normalized)
        .where('username', isLessThan: end)
        .limit(20)
        .get();
    return snapshot.docs.map(YepsterUser.fromFirestore).toList();
  }

  Future<bool> isUsernameAvailable(String rawUsername) async {
    final username = UsernameConstants.normalize(rawUsername);
    final doc = await _usernames.doc(username).get();
    return !doc.exists;
  }

  Future<String?> getEmailByUsername(String rawUsername) async {
    final username = UsernameConstants.normalize(rawUsername);
    final doc = await _usernames.doc(username).get();
    if (doc.exists) {
      return doc.data()?['email'] as String?;
    }
    return null;
  }

  /// Check if an email is already registered by any user.
  Future<bool> isEmailTaken(String email) async {
    final normalized = email.trim().toLowerCase();
    final snapshot = await _users
        .where('email', isEqualTo: normalized)
        .limit(1)
        .get();
    return snapshot.docs.isNotEmpty;
  }

  /// Completes onboarding: reserves username and writes profile (transaction).
  Future<void> completeOnboarding({
    required String uid,
    required String email,
    required String displayName,
    required String rawUsername,
    String? photoUrl,
    String? publicKey,
  }) async {
    final username = UsernameConstants.normalize(rawUsername);
    final userRef = _users.doc(uid);
    final handleRef = _usernames.doc(username);

    await _firestore.runTransaction((tx) async {
      final existingHandle = await tx.get(handleRef);
      if (existingHandle.exists) {
        final owner = existingHandle.data()?['userId'];
        if (owner != uid) {
          throw Exception('ID pengguna sudah dipakai.');
        }
      } else {
        tx.set(handleRef, {
          'userId': uid,
          'email': email,
        });
      }

      tx.set(
        userRef,
        {
          'email': email,
          'displayName': displayName.trim(),
          'username': username,
          'photoUrl': photoUrl ?? '',
          'profileComplete': true,
          if (publicKey != null) 'publicKey': publicKey,
          'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  Future<void> migrateUsernameIfNeeded(YepsterUser user) async {
    if (user.username.isNotEmpty && !user.username.startsWith('@')) {
      final newUsername = '@${user.username}';
      final userRef = _users.doc(user.uid);
      final newHandleRef = _usernames.doc(newUsername);
      
      await _firestore.runTransaction((tx) async {
        tx.set(newHandleRef, {
          'userId': user.uid,
          'email': user.email,
        });
        tx.update(userRef, {
          'username': newUsername,
        });
      });
    }
  }

  Future<void> reserveUsernameOnRegister({
    required String uid,
    required String email,
    required String rawUsername,
  }) async {
    final username = UsernameConstants.normalize(rawUsername);
    final userRef = _users.doc(uid);
    final handleRef = _usernames.doc(username);

    await _firestore.runTransaction((tx) async {
      final existingHandle = await tx.get(handleRef);
      if (existingHandle.exists) {
        throw Exception('Username already taken.');
      }
      tx.set(handleRef, {
        'userId': uid,
        'email': email,
      });
      tx.set(
        userRef,
        {
          'email': email,
          'username': username,
          'profileComplete': false,
          'createdAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    });
  }

  Future<void> updateProfile({
    required String uid,
    required String displayName,
    String? email,
    String? photoUrl,
    String? publicKey,
  }) async {
    await _users.doc(uid).set(
      {
        'displayName': displayName.trim(),
        if (email != null) 'email': email.trim(),
        if (photoUrl != null) 'photoUrl': photoUrl,
        if (publicKey != null) 'publicKey': publicKey,
      },
      SetOptions(merge: true),
    );
  }

  /// Update the emailVerified field in Firestore to match Firebase Auth status.
  Future<void> syncEmailVerified(String uid, bool verified) async {
    await _users.doc(uid).set(
      {'emailVerified': verified},
      SetOptions(merge: true),
    );
  }

  /// Change user email with limit of 2 changes per month.
  /// Checks for duplicates before proceeding.
  Future<void> changeEmail({
    required String uid,
    required String newEmail,
    required List<DateTime> existingChanges,
  }) async {
    // Check how many changes happened in the last 30 days
    final now = DateTime.now();
    final thirtyDaysAgo = now.subtract(const Duration(days: 30));
    final recentChanges = existingChanges
        .where((d) => d.isAfter(thirtyDaysAgo))
        .toList();

    if (recentChanges.length >= 2) {
      throw Exception(
        'You can only change your email 2 times per month. '
        'Please try again later.',
      );
    }

    // Check if email is already taken
    final taken = await isEmailTaken(newEmail);
    if (taken) {
      throw Exception('This email is already in use by another account.');
    }

    // Record the change timestamp
    await _users.doc(uid).set(
      {
        'emailChanges': FieldValue.arrayUnion([Timestamp.fromDate(now)]),
      },
      SetOptions(merge: true),
    );
  }

  Future<void> addFcmToken(String uid, String token) async {
    await _users.doc(uid).set(
      {
        'fcmTokens': FieldValue.arrayUnion([token])
      },
      SetOptions(merge: true),
    );
  }

  Future<String> uploadProfilePhoto({
    required String uid,
    required Uint8List bytes,
    required String contentType,
  }) async {
    if (!SupabaseConfig.isConfigured) {
      throw Exception(
        'Supabase is not configured. Please run the app with '
        'SUPABASE_URL and SUPABASE_ANON_KEY (see supabase.local.env.example).',
      );
    }

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      throw Exception('Must be logged in to upload photos.');
    }

    await refreshFirebaseIdTokenForSupabase();

    final path = SupabaseStoragePaths.avatarProfile(uid);
    try {
      await _storageClient.storage.from(_mediaBucket).uploadBinary(
            path,
            bytes,
            fileOptions: FileOptions(
              contentType: contentType,
              upsert: true,
            ),
          );
    } on StorageException catch (e) {
      final msg = e.message.toLowerCase();
      String hint = '';
      if (msg.contains('invalid path')) {
        hint =
            ' Check bucket "$_mediaBucket" and SUPABASE_URL (without /rest/v1).';
      } else if (msg.contains('row-level security') ||
          msg.contains('row level security')) {
        hint =
            ' Re-run supabase/storage_policies.sql and enable '
            'Third-Party Auth → Firebase (yepster-6dd70) in Supabase.';
      }
      throw Exception('Photo upload failed:${hint.isEmpty ? " ${e.message}" : hint}');
    }

    return _storageClient.storage.from(_mediaBucket).getPublicUrl(path);
  }
}
