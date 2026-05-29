/// Object paths inside the Supabase Storage bucket.
class SupabaseStoragePaths {
  /// `avatars/{firebaseUid}/profile.jpg`
  static String avatarProfile(String firebaseUid) {
    final uid = firebaseUid.trim();
    if (uid.isEmpty) {
      throw ArgumentError('UID kosong — tidak bisa upload foto.');
    }
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(uid)) {
      throw ArgumentError('UID tidak valid untuk path storage.');
    }
    return 'avatars/$uid/profile.jpg';
  }
}
