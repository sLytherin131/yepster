import 'dart:typed_data';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/theme/theme_provider.dart';
import '../providers/auth_providers.dart';

class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  static const routePath = '/profile';
  static const routeName = 'profile';

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  Uint8List? _newPhotoBytes;
  bool _loading = false;
  bool _initialized = false;
  bool _shownVerificationDialog = false;

  @override
  void dispose() {
    _displayNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final file = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (file != null) {
      final bytes = await file.readAsBytes();
      if (mounted) {
        setState(() => _newPhotoBytes = bytes);
      }
    }
  }

  Future<void> _save() async {
    final authUser = ref.read(firebaseAuthProvider).currentUser;
    final profile = ref.read(currentYepsterUserProvider).value;
    if (authUser == null || profile == null) {
      return;
    }

    setState(() => _loading = true);
    try {
      var photoUrl = profile.photoUrl;
      if (_newPhotoBytes != null) {
        photoUrl = await ref.read(userRepositoryProvider).uploadProfilePhoto(
              uid: authUser.uid,
              bytes: _newPhotoBytes!,
              contentType: 'image/jpeg',
            );
      }

      // Handle email update with 2x/month limit and duplicate check
      final newEmail = _emailController.text.trim();
      final emailChanged = newEmail.isNotEmpty && newEmail != authUser.email;
      if (emailChanged) {
        try {
          // Check limits and duplicates via UserRepository
          await ref.read(userRepositoryProvider).changeEmail(
                uid: authUser.uid,
                newEmail: newEmail,
                existingChanges: profile.emailChanges,
              );
          
          // If checks pass, proceed with Firebase email update
          await ref.read(authRepositoryProvider).updateEmail(email: newEmail);
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Verification link sent to your new email. '
                  'Open the link to complete the email change.',
                ),
                duration: Duration(seconds: 5),
              ),
            );
          }
        } on FirebaseAuthException catch (e) {
          if (mounted) {
            final msg = e.code == 'requires-recent-login'
                ? 'Please sign out and sign in again before changing email.'
                : 'Failed to update email: ${e.message}';
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(msg)),
            );
          }
        } catch (e) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
            );
          }
          // Don't proceed with profile save if email change failed
          setState(() => _loading = false);
          return;
        }
      }

      await ref.read(userRepositoryProvider).updateProfile(
            uid: authUser.uid,
            displayName: _displayNameController.text,
            photoUrl: photoUrl,
          );

      if (mounted) {
        if (!emailChanged) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Profile saved.')),
          );
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) Navigator.of(context).pop();
        });
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _resendVerification() async {
    try {
      await ref.read(authRepositoryProvider).sendEmailVerification();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Verification email sent.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  void _showVerificationDialog(BuildContext context) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: const Text('Verifikasi Email Diperlukan'),
        content: const Text(
          'Silakan verifikasi email Anda untuk dapat menggunakan aplikasi ini. '
          'Cek inbox Anda untuk link verifikasi.',
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              _resendVerification();
            },
            child: const Text('Kirim Ulang'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authUser = ref.watch(authStateChangesProvider).value;
    final profileAsync = ref.watch(currentYepsterUserProvider);
    final profile = profileAsync.value;

    if (profile != null && !_initialized) {
      _displayNameController.text = profile.displayName;
      _emailController.text = authUser?.email ?? '';
      _initialized = true;
    }

    // Show verification dialog if email is not verified and dialog hasn't been shown yet
    if (authUser != null && !authUser.emailVerified && !_shownVerificationDialog) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() => _shownVerificationDialog = true);
          _showVerificationDialog(context);
        }
      });
    }

    // Calculate remaining email changes this month
    int remainingEmailChanges = 2;
    if (profile != null) {
      final now = DateTime.now();
      final thirtyDaysAgo = now.subtract(const Duration(days: 30));
      final recentChanges = profile.emailChanges
          .where((d) => d.isAfter(thirtyDaysAgo))
          .length;
      remainingEmailChanges = (2 - recentChanges).clamp(0, 2);
    }

    ImageProvider? avatarImage;
    if (_newPhotoBytes != null) {
      avatarImage = MemoryImage(_newPhotoBytes!);
    } else {
      final photoUrl = profile?.photoUrl;
      if (photoUrl != null && photoUrl.isNotEmpty) {
        avatarImage = NetworkImage(photoUrl);
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: profileAsync.isLoading && profile == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: GestureDetector(
                          onTap: _pickPhoto,
                          child: CircleAvatar(
                            radius: 48,
                            backgroundImage: avatarImage,
                            child: _newPhotoBytes == null &&
                                    (profile?.photoUrl == null ||
                                        profile!.photoUrl!.isEmpty)
                                ? const Icon(Icons.person, size: 40)
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Text(
                          profile?.mention ?? '',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      const SizedBox(height: 24),
                      TextField(
                        controller: _emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.email_outlined),
                          helperText: remainingEmailChanges > 0
                              ? '$remainingEmailChanges email change(s) remaining this month'
                              : 'Email change limit reached (2/month)',
                          helperStyle: TextStyle(
                            color: remainingEmailChanges > 0
                                ? null
                                : Theme.of(context).colorScheme.error,
                          ),
                        ),
                        enabled: remainingEmailChanges > 0,
                      ),
                      if (authUser != null && !authUser.emailVerified) ...[
                        Card(
                          color: Theme.of(context).colorScheme.errorContainer,
                          child: ListTile(
                            title: const Text('Email not verified'),
                            subtitle: const Text(
                              'Check your inbox for the verification link.',
                            ),
                            trailing: TextButton(
                              onPressed: _resendVerification,
                              child: const Text('Resend'),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                      TextField(
                        controller: _displayNameController,
                        decoration: const InputDecoration(
                          labelText: 'Display Name',
                          prefixIcon: Icon(Icons.badge_outlined),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Username ${profile?.username ?? ''} cannot be changed.',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                      const SizedBox(height: 24),
                      DropdownButtonFormField<ThemeMode>(
                        value: ref.watch(themeModeProvider),
                        decoration: const InputDecoration(
                          labelText: 'App Theme',
                          prefixIcon: Icon(Icons.palette_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: ThemeMode.system,
                            child: Text('System (Auto)'),
                          ),
                          DropdownMenuItem(
                            value: ThemeMode.light,
                            child: Text('Light'),
                          ),
                          DropdownMenuItem(
                            value: ThemeMode.dark,
                            child: Text('Dark'),
                          ),
                        ],
                        onChanged: (value) {
                          if (value != null) {
                            ref.read(themeModeProvider.notifier).setMode(value);
                          }
                        },
                      ),
                      const SizedBox(height: 24),
                      FilledButton(
                        onPressed: _loading ? null : _save,
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Save'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}
