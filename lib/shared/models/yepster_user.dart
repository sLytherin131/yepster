import 'package:cloud_firestore/cloud_firestore.dart';

/// Firestore `users/{uid}` profile (email auth + Discord-style username).
class YepsterUser {
  const YepsterUser({
    required this.uid,
    required this.email,
    required this.displayName,
    required this.username,
    required this.profileComplete,
    this.photoUrl,
    this.publicKey,
    this.emailVerified = false,
    this.fcmTokens = const [],
    this.emailChanges = const [],
    this.createdAt,
  });

  final String uid;
  final String email;
  final String displayName;
  final String username;
  final bool profileComplete;
  final String? photoUrl;
  final String? publicKey;
  final bool emailVerified;
  final List<String> fcmTokens;
  final List<DateTime> emailChanges;
  final DateTime? createdAt;

  String get mention => username.startsWith('@') ? username : '@$username';

  factory YepsterUser.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final created = data['createdAt'];
    
    // Parse fcmTokens list
    final tokensRaw = data['fcmTokens'];
    List<String> tokens = [];
    if (tokensRaw is List) {
      tokens = tokensRaw.map((e) => e.toString()).toList();
    }

    // Parse emailChanges list
    final changesRaw = data['emailChanges'];
    List<DateTime> changes = [];
    if (changesRaw is List) {
      changes = changesRaw
          .map((e) => e is Timestamp ? e.toDate() : DateTime.tryParse(e.toString()))
          .whereType<DateTime>()
          .toList();
    }

    return YepsterUser(
      uid: doc.id,
      email: data['email'] as String? ?? '',
      displayName: data['displayName'] as String? ?? '',
      username: data['username'] as String? ?? '',
      profileComplete: data['profileComplete'] as bool? ?? false,
      photoUrl: data['photoUrl'] as String?,
      publicKey: data['publicKey'] as String?,
      emailVerified: data['emailVerified'] as bool? ?? false,
      fcmTokens: tokens,
      emailChanges: changes,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'email': email,
      'displayName': displayName,
      'username': username,
      'profileComplete': profileComplete,
      'photoUrl': photoUrl ?? '',
      'emailVerified': emailVerified,
      if (publicKey != null) 'publicKey': publicKey,
      if (fcmTokens.isNotEmpty) 'fcmTokens': fcmTokens,
      if (emailChanges.isNotEmpty)
        'emailChanges': emailChanges.map((d) => Timestamp.fromDate(d)).toList(),
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
    };
  }
}
