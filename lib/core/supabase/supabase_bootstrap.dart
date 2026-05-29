import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:gotrue/gotrue.dart' as gotrue;
import 'package:supabase_flutter/supabase_flutter.dart';

import 'supabase_config.dart';

/// Initializes Supabase with the current Firebase user's ID token.
Future<void> bootstrapSupabase() async {
  if (!SupabaseConfig.isConfigured) {
    if (kDebugMode) {
      debugPrint(
        'Supabase: SUPABASE_URL / SUPABASE_ANON_KEY not set. '
        'Photo upload will fail until configured (see supabase.local.env.example).',
      );
    }
    return;
  }

  await Supabase.initialize(
    url: SupabaseConfig.apiUrl,
    anonKey: SupabaseConfig.anonKey,
    debug: kDebugMode,
    accessToken: () async {
      return FirebaseAuth.instance.currentUser?.getIdToken();
    },
  );

  await refreshFirebaseIdTokenForSupabase();
}

/// Syncs Firebase session to Supabase so Storage RLS sees `auth.jwt()->>'sub'`.
Future<void> refreshFirebaseIdTokenForSupabase() async {
  if (!SupabaseConfig.isConfigured) {
    return;
  }

  final user = FirebaseAuth.instance.currentUser;
  if (user == null) {
    return;
  }

  final token = await user.getIdToken(true);
  if (token == null || token.isEmpty) {
    return;
  }

  try {
    await Supabase.instance.client.auth.signInWithIdToken(
      provider: const gotrue.OAuthProvider('firebase'),
      idToken: token,
    );
  } catch (e) {
    if (kDebugMode) {
      debugPrint(
        'Supabase signInWithIdToken(firebase) failed: $e. '
        'Enable Third-Party Auth → Firebase (yepster-6dd70) in Supabase Dashboard.',
      );
    }
  }
}
