import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../shared/models/yepster_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/chat_providers.dart';

class CreateGroupScreen extends ConsumerStatefulWidget {
  const CreateGroupScreen({super.key});

  static const routePath = '/create-group';
  static const routeName = 'create-group';

  @override
  ConsumerState<CreateGroupScreen> createState() => _CreateGroupScreenState();
}

class _CreateGroupScreenState extends ConsumerState<CreateGroupScreen> {
  final _groupNameController = TextEditingController();
  final _searchController = TextEditingController();
  final _selectedMembers = <YepsterUser>[];
  List<YepsterUser> _searchResults = [];
  bool _searching = false;
  bool _creating = false;
  Uint8List? _photoBytes;

  @override
  void dispose() {
    _groupNameController.dispose();
    _searchController.dispose();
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
    if (file == null) return;
    final bytes = await file.readAsBytes();
    setState(() => _photoBytes = bytes);
  }

  Future<void> _searchUsers() async {
    final query = _searchController.text.trim().toLowerCase();
    if (query.length < 2) return;

    setState(() => _searching = true);
    try {
      final repo = ref.read(userRepositoryProvider);
      final results = await repo.searchByUsernamePrefix(query);
      final me = ref.read(firebaseAuthProvider).currentUser?.uid;
      final selectedIds = _selectedMembers.map((u) => u.uid).toSet();
      setState(() {
        _searchResults = results
            .where((u) => u.uid != me && !selectedIds.contains(u.uid))
            .toList();
      });
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  void _addMember(YepsterUser user) {
    setState(() {
      _selectedMembers.add(user);
      _searchResults.removeWhere((u) => u.uid == user.uid);
    });
  }

  void _removeMember(YepsterUser user) {
    setState(() {
      _selectedMembers.removeWhere((u) => u.uid == user.uid);
    });
  }

  Future<void> _createGroup() async {
    final name = _groupNameController.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a group name.')),
      );
      return;
    }
    if (_selectedMembers.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Add at least 1 member.')),
      );
      return;
    }

    final me = ref.read(firebaseAuthProvider).currentUser;
    if (me == null) return;

    setState(() => _creating = true);
    try {
      String? groupPhotoUrl;
      if (_photoBytes != null) {
        groupPhotoUrl = await ref.read(userRepositoryProvider).uploadProfilePhoto(
              uid: 'groups/${DateTime.now().millisecondsSinceEpoch}',
              bytes: _photoBytes!,
              contentType: 'image/jpeg',
            );
      }

      final chatId = await ref.read(chatRepositoryProvider).createGroupChat(
            creatorId: me.uid,
            title: name,
            memberIds: _selectedMembers.map((u) => u.uid).toList(),
            groupPhotoUrl: groupPhotoUrl,
          );

      if (mounted) {
        context.go('/chat/$chatId');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('New Group'),
        actions: [
          TextButton.icon(
            onPressed: _creating ? null : _createGroup,
            icon: _creating
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.check),
            label: const Text('Create'),
          ),
        ],
      ),
      body: Column(
        children: [
          // Group info section
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _pickPhoto,
                  child: CircleAvatar(
                    radius: 32,
                    backgroundImage:
                        _photoBytes != null ? MemoryImage(_photoBytes!) : null,
                    child: _photoBytes == null
                        ? const Icon(Icons.camera_alt, size: 24)
                        : null,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: TextField(
                    controller: _groupNameController,
                    decoration: const InputDecoration(
                      labelText: 'Group Name',
                      hintText: 'e.g. High School Friends',
                      prefixIcon: Icon(Icons.group),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const Divider(),

          // Selected members chips
          if (_selectedMembers.isNotEmpty)
            SizedBox(
              height: 56,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: _selectedMembers.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final user = _selectedMembers[index];
                  return Chip(
                    avatar: CircleAvatar(
                      backgroundImage: user.photoUrl != null &&
                              user.photoUrl!.isNotEmpty
                          ? NetworkImage(user.photoUrl!)
                          : null,
                      child: user.photoUrl == null || user.photoUrl!.isEmpty
                          ? Text(user.displayName.isNotEmpty
                              ? user.displayName[0].toUpperCase()
                              : '?')
                          : null,
                    ),
                    label: Text(user.displayName),
                    deleteIcon: const Icon(Icons.close, size: 16),
                    onDeleted: () => _removeMember(user),
                  );
                },
              ),
            ),

          // Search bar
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: const InputDecoration(
                      labelText: 'Search Members',
                      hintText: '@username',
                      prefixIcon: Icon(Icons.person_search),
                    ),
                    onSubmitted: (_) => _searchUsers(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _searching ? null : _searchUsers,
                  child: _searching
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Text('Search'),
                ),
              ],
            ),
          ),

          // Search results
          Expanded(
            child: _searchResults.isEmpty
                ? Center(
                    child: Text(
                      'Search for friends to add to the group.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  )
                : ListView.separated(
                    itemCount: _searchResults.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final user = _searchResults[index];
                      return ListTile(
                        leading: CircleAvatar(
                          backgroundImage: user.photoUrl != null &&
                                  user.photoUrl!.isNotEmpty
                              ? NetworkImage(user.photoUrl!)
                              : null,
                          child: user.photoUrl == null ||
                                  user.photoUrl!.isEmpty
                              ? Text(
                                  user.displayName.isNotEmpty
                                      ? user.displayName[0].toUpperCase()
                                      : '?',
                                )
                              : null,
                        ),
                        title: Text(user.displayName),
                        subtitle: Text(user.mention),
                        trailing: IconButton(
                          icon: const Icon(Icons.add_circle_outline),
                          color: theme.colorScheme.primary,
                          onPressed: () => _addMember(user),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
