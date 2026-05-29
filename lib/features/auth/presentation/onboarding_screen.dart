import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/security/e2ee_service.dart';
import '../providers/auth_providers.dart';
import 'profile_screen.dart';

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});

  static const routePath = '/onboarding';
  static const routeName = 'onboarding';

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();
  final _displayNameController = TextEditingController();
  Uint8List? _photoBytes;
  bool _loading = false;

  @override
  void dispose() {
    _displayNameController.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    final picker = ImagePicker();
    final file = await picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 512,
      maxHeight: 512,
      imageQuality: 85,
    );
    if (file == null) {
      return;
    }
    final bytes = await file.readAsBytes();
    setState(() => _photoBytes = bytes);
  }


  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) {
      return;
    }
    
    final authUser = ref.read(firebaseAuthProvider).currentUser;
    if (authUser == null) {
      return;
    }

    setState(() => _loading = true);
    try {
      var photoUrl = '';
      if (_photoBytes != null) {
        photoUrl = await ref.read(userRepositoryProvider).uploadProfilePhoto(
              uid: authUser.uid,
              bytes: _photoBytes!,
              contentType: 'image/jpeg',
            );
      }

      // Generate E2EE KeyPair
      final e2eeService = ref.read(e2eeServiceProvider);
      final hasKey = await e2eeService.hasKeyPair();
      String? publicKey;
      if (!hasKey) {
        publicKey = await e2eeService.generateAndSaveKeyPair();
      }

      // Get the existing username from the user profile
      final profile = await ref.read(userRepositoryProvider).getUser(authUser.uid);
      final existingUsername = profile?.username ?? '';

      await ref.read(userRepositoryProvider).completeOnboarding(
            uid: authUser.uid,
            email: authUser.email ?? '',
            displayName: _displayNameController.text.trim(),
            rawUsername: existingUsername,
            photoUrl: photoUrl.isEmpty ? null : photoUrl,
            publicKey: publicKey,
          );
      if (mounted) {
        context.go(ProfileScreen.routePath);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Complete Profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Choose a display name and upload a profile picture.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 24),
                    Center(
                      child: GestureDetector(
                        onTap: _pickPhoto,
                        child: CircleAvatar(
                          radius: 48,
                          backgroundImage:
                              _photoBytes != null ? MemoryImage(_photoBytes!) : null,
                          child: _photoBytes == null
                              ? const Icon(Icons.camera_alt, size: 32)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: TextButton(
                        onPressed: _pickPhoto,
                        child: const Text('Profile photo (optional)'),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _displayNameController,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(
                        labelText: 'Display Name',
                        prefixIcon: Icon(Icons.badge_outlined),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().length < 2) {
                          return 'At least 2 characters';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _loading ? null : _submit,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Text('Done'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
