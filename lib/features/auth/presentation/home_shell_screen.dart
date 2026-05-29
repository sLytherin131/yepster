import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/security/e2ee_service.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/theme/theme_provider.dart';
import '../../chat/presentation/new_chat_options_screen.dart';
import '../../chat/providers/chat_providers.dart';
import '../../../shared/models/yepster_user.dart';
import '../providers/auth_providers.dart';

class HomeShellScreen extends ConsumerStatefulWidget {
  const HomeShellScreen({super.key});

  static const routePath = '/home';
  static const routeName = 'home';

  @override
  ConsumerState<HomeShellScreen> createState() => _HomeShellScreenState();
}

class _HomeShellScreenState extends ConsumerState<HomeShellScreen> {
  int _currentIndex = 0;
  bool _checkingKey = false;

  // Profile ("You" tab) state
  final _displayNameController = TextEditingController();
  final _emailController = TextEditingController();
  Uint8List? _newPhotoBytes;
  bool _savingProfile = false;
  bool _profileInitialized = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _ensureE2eeKey();
      _initFcm();
      _syncEmailVerified();
    });
  }

  @override
  void dispose() {
    _displayNameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _initFcm() async {
    final authUser = ref.read(firebaseAuthProvider).currentUser;
    if (authUser != null) {
      await ref.read(fcmServiceProvider).initialize(authUser.uid);
    }
  }

  /// Sync the Firebase Auth emailVerified status to Firestore
  /// so that unverified users are excluded from search results.
  Future<void> _syncEmailVerified() async {
    try {
      final authUser = ref.read(firebaseAuthProvider).currentUser;
      if (authUser != null) {
        await authUser.reload();
        await ref.read(userRepositoryProvider).syncEmailVerified(
              authUser.uid,
              authUser.emailVerified,
            );
      }
    } catch (e) {
      debugPrint('Error syncing emailVerified: $e');
    }
  }

  Future<void> _ensureE2eeKey() async {
    if (_checkingKey) return;
    _checkingKey = true;

    try {
      final authUser = ref.read(firebaseAuthProvider).currentUser;
      final profile = ref.read(currentYepsterUserProvider).value;
      
      if (authUser != null && profile != null && profile.publicKey == null) {
        final e2eeService = ref.read(e2eeServiceProvider);
        final hasKey = await e2eeService.hasKeyPair();
        String? publicKey;
        
        if (!hasKey) {
          publicKey = await e2eeService.generateAndSaveKeyPair();
        } else {
          publicKey = await e2eeService.generateAndSaveKeyPair();
        }
        
        await ref.read(userRepositoryProvider).updateProfile(
          uid: authUser.uid,
          displayName: profile.displayName,
          publicKey: publicKey,
        );
      }
    } catch (e) {
      debugPrint('Error ensuring E2EE key: $e');
    } finally {
      _checkingKey = false;
    }
  }

  // Profile picture picker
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

  // Save profile changes
  Future<void> _saveProfile() async {
    final authUser = ref.read(firebaseAuthProvider).currentUser;
    final profile = ref.read(currentYepsterUserProvider).value;
    if (authUser == null || profile == null) return;

    setState(() => _savingProfile = true);
    try {
      var photoUrl = profile.photoUrl;
      if (_newPhotoBytes != null) {
        photoUrl = await ref.read(userRepositoryProvider).uploadProfilePhoto(
              uid: authUser.uid,
              bytes: _newPhotoBytes!,
              contentType: 'image/jpeg',
            );
      }

      await ref.read(userRepositoryProvider).updateProfile(
            uid: authUser.uid,
            displayName: _displayNameController.text.trim(),
            photoUrl: photoUrl,
          );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error saving profile: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _savingProfile = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authUser = ref.watch(authStateChangesProvider).value;
    final profileAsync = ref.watch(currentYepsterUserProvider);
    final profile = profileAsync.value;
    final theme = Theme.of(context);

    ref.listen<AsyncValue<YepsterUser?>>(currentYepsterUserProvider, (previous, next) {
      final user = next.value;
      if (user != null) {
        ref.read(userRepositoryProvider).migrateUsernameIfNeeded(user);
      }
    });

    // Auto-fill profile textfields once loaded
    if (profile != null && !_profileInitialized) {
      _displayNameController.text = profile.displayName;
      _emailController.text = authUser?.email ?? '';
      _profileInitialized = true;
    }

    return Scaffold(
      appBar: AppBar(
        title: const AppTitle(height: 38), // Increased size of the logo
        elevation: 0,
      ),
      body: Stack(
        children: [
          // Content Area
          Positioned.fill(
            child: _buildTabContent(authUser, profile, theme),
          ),

          // Floating FAB above the navigation island on the right side
          if (_currentIndex == 0) // Only show add chat button on chats tab
            Positioned(
              bottom: 100, // Positioned above the island navbar
              right: 20,
              child: FloatingActionButton.extended(
                onPressed: () => context.push(NewChatOptionsScreen.routePath),
                icon: const Icon(Icons.chat_outlined),
                label: const Text('New Chat'),
                backgroundColor: theme.colorScheme.primaryContainer,
                foregroundColor: theme.colorScheme.onPrimaryContainer,
                elevation: 4,
              ),
            ),

          // Island Bottom Navigation Bar
          Positioned(
            bottom: 20,
            left: 24,
            right: 24,
            child: _buildIslandNavbar(theme),
          ),
        ],
      ),
    );
  }

  Widget _buildTabContent(dynamic authUser, dynamic profile, ThemeData theme) {
    switch (_currentIndex) {
      case 0:
        return _buildChatsTab(authUser, profile, theme);
      case 1:
        return _buildSettingsTab(authUser, theme);
      case 2:
        return _buildYouTab(profile, theme);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildChatsTab(dynamic authUser, dynamic profile, ThemeData theme) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = constraints.maxWidth > 600 ? 48.0 : 16.0;

        return ListView(
          padding: EdgeInsets.fromLTRB(
            horizontalPadding,
            16,
            horizontalPadding,
            120, // Bottom padding to clear bottom bar & FAB
          ),
          children: [
            if (authUser != null && !authUser.emailVerified)
              Card(
                color: theme.colorScheme.tertiaryContainer,
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  leading: const Icon(Icons.mark_email_unread_outlined),
                  title: const Text('Verify Email'),
                  subtitle: const Text(
                    'Open the link sent to your email to activate your account.',
                  ),
                  trailing: TextButton(
                    onPressed: () =>
                        ref.read(authRepositoryProvider).sendEmailVerification(),
                    child: const Text('Resend'),
                  ),
                ),
              ),
            if (profile != null)
              Card(
                margin: const EdgeInsets.only(bottom: 16),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundImage: profile.photoUrl != null &&
                            profile.photoUrl!.isNotEmpty
                        ? NetworkImage(profile.photoUrl!)
                        : null,
                    child: profile.photoUrl == null || profile.photoUrl!.isEmpty
                        ? Text(
                            profile.displayName.isNotEmpty
                                ? profile.displayName[0].toUpperCase()
                                : '?',
                          )
                        : null,
                  ),
                  title: Text(profile.displayName),
                  subtitle: Text('${profile.mention} · ${profile.email}'),
                ),
              ),
            Text('Conversations', style: theme.textTheme.titleLarge),
            const SizedBox(height: 8),
            Consumer(
              builder: (context, ref, child) {
                final chatsAsync = ref.watch(userChatsProvider);
                return chatsAsync.when(
                  loading: () => const Center(child: CircularProgressIndicator()),
                  error: (err, stack) => Text('Error: $err'),
                  data: (chats) {
                    if (chats.isEmpty) {
                      return Card(
                        child: ListTile(
                          leading: Icon(
                            Icons.chat_bubble_outline,
                            color: theme.colorScheme.primary,
                          ),
                          title: const Text('No conversations yet'),
                          subtitle: const Text(
                            'Start chatting by finding a friend with their unique ID.',
                          ),
                        ),
                      );
                    }
                    
                    return ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: chats.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        final chat = chats[index];
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundImage: chat.type == 'group' &&
                                      chat.groupPhotoUrl != null &&
                                      chat.groupPhotoUrl!.isNotEmpty
                                  ? NetworkImage(chat.groupPhotoUrl!)
                                  : null,
                              child: chat.type == 'group' &&
                                      chat.groupPhotoUrl != null &&
                                      chat.groupPhotoUrl!.isNotEmpty
                                  ? null
                                  : Icon(chat.type == 'group'
                                      ? Icons.group
                                      : Icons.person),
                            ),
                            title: Text(chat.title ?? 'Direct Chat'),
                            subtitle: Text(
                              chat.lastMessage != null &&
                                      chat.lastMessage!.contains(':')
                                  ? '🔒 Encrypted message'
                                  : chat.lastMessage ?? 'No messages yet',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            onTap: () {
                              context.push('/chat/${chat.id}');
                            },
                          ),
                        );
                      },
                    );
                  },
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _buildSettingsTab(dynamic authUser, ThemeData theme) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Settings', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 24),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Appearance', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 16),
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
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Card(
                child: Column(
                  children: [
                    ListTile(
                      leading: const Icon(Icons.info_outline),
                      title: const Text('App Version'),
                      subtitle: const Text('1.0.0 (Build 1)'),
                    ),
                    const Divider(height: 1),
                    ListTile(
                      leading: const Icon(Icons.security),
                      title: const Text('E2EE Encryption'),
                      subtitle: const Text('Active and secure'),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: theme.colorScheme.error,
                  foregroundColor: theme.colorScheme.onError,
                ),
                onPressed: () => ref.read(authRepositoryProvider).signOut(),
                icon: const Icon(Icons.logout),
                label: const Text('Sign Out'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildYouTab(dynamic profile, ThemeData theme) {
    if (profile == null) {
      return const Center(child: CircularProgressIndicator());
    }

    ImageProvider? avatarImage;
    if (_newPhotoBytes != null) {
      avatarImage = MemoryImage(_newPhotoBytes!);
    } else if (profile.photoUrl != null && profile.photoUrl!.isNotEmpty) {
      avatarImage = NetworkImage(profile.photoUrl!);
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 120),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 500),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Edit Profile', style: theme.textTheme.headlineMedium),
              const SizedBox(height: 24),
              Center(
                child: GestureDetector(
                  onTap: _pickPhoto,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 54,
                        backgroundImage: avatarImage,
                        child: avatarImage == null
                            ? const Icon(Icons.person, size: 48)
                            : null,
                      ),
                      Positioned(
                        bottom: 0,
                        right: 0,
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.primary,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.camera_alt,
                            size: 16,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Text(
                  profile.mention,
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              TextField(
                controller: _displayNameController,
                decoration: const InputDecoration(
                  labelText: 'Display Name',
                  prefixIcon: Icon(Icons.badge_outlined),
                ),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: _emailController,
                readOnly: true,
                decoration: const InputDecoration(
                  labelText: 'Email Address (Read-only)',
                  prefixIcon: Icon(Icons.email_outlined),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Username ${profile.username.startsWith('@') ? profile.username : '@${profile.username}'} is permanent and cannot be modified.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 32),
              FilledButton(
                onPressed: _savingProfile ? null : _saveProfile,
                child: _savingProfile
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Save Profile'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // Premium Custom Floating Island Navigation Bar
  Widget _buildIslandNavbar(ThemeData theme) {
    return Container(
      height: 68,
      decoration: BoxDecoration(
        color: theme.colorScheme.surface.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.15),
            blurRadius: 16,
            spreadRadius: 2,
            offset: const Offset(0, 4),
          ),
        ],
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.5),
          width: 1,
        ),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _buildNavItem(0, Icons.chat_bubble_outline, Icons.chat_bubble, 'Chats', theme),
          _buildNavItem(1, Icons.settings_outlined, Icons.settings, 'Settings', theme),
          _buildNavItem(2, Icons.person_outline, Icons.person, 'You', theme),
        ],
      ),
    );
  }

  Widget _buildNavItem(int index, IconData outlineIcon, IconData filledIcon, String label, ThemeData theme) {
    final isSelected = _currentIndex == index;
    final color = isSelected ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;

    return InkWell(
      onTap: () {
        setState(() {
          _currentIndex = index;
        });
      },
      borderRadius: BorderRadius.circular(16),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSelected ? filledIcon : outlineIcon,
              color: color,
              size: 24,
            ),
            const SizedBox(height: 4),
            Text(
              label,
              style: theme.textTheme.labelSmall?.copyWith(
                color: color,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
