import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../shared/models/yepster_user.dart';
import '../../auth/providers/auth_providers.dart';
import '../providers/chat_providers.dart';
import 'chat_screen.dart'; // contains chatDetailProvider and userProfileProvider

class GroupInfoScreen extends ConsumerStatefulWidget {
  const GroupInfoScreen({super.key, required this.chatId});

  final String chatId;

  static const routeName = 'group-info';

  @override
  ConsumerState<GroupInfoScreen> createState() => _GroupInfoScreenState();
}

class _GroupInfoScreenState extends ConsumerState<GroupInfoScreen> {
  final _searchController = TextEditingController();
  List<YepsterUser> _searchResults = [];
  bool _searching = false;
  bool _loadingAction = false;
  bool _showAddMemberSection = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _searchUsers(List<String> currentMembers) async {
    final query = _searchController.text.trim().toLowerCase();
    if (query.length < 2) return;

    setState(() => _searching = true);
    try {
      final repo = ref.read(userRepositoryProvider);
      final results = await repo.searchByUsernamePrefix(query);
      final me = ref.read(firebaseAuthProvider).currentUser?.uid;
      final currentMemberSet = currentMembers.toSet();

      setState(() {
        _searchResults = results
            .where((u) => u.uid != me && !currentMemberSet.contains(u.uid))
            .toList();
      });
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Search failed: ${e.toString()}')),
        );
      }
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _addMember(String memberId) async {
    final me = ref.read(firebaseAuthProvider).currentUser;
    if (me == null) return;

    setState(() => _loadingAction = true);
    try {
      await ref.read(chatRepositoryProvider).addMemberToGroup(
            widget.chatId,
            me.uid,
            memberId,
          );
      setState(() {
        _showAddMemberSection = false;
        _searchController.clear();
        _searchResults.clear();
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Anggota berhasil ditambahkan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAction = false);
    }
  }

  Future<void> _removeMember(String memberId) async {
    final me = ref.read(firebaseAuthProvider).currentUser;
    if (me == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluarkan Anggota', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Apakah Anda yakin ingin mengeluarkan anggota ini dari grup?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Keluarkan'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _loadingAction = true);
    try {
      await ref.read(chatRepositoryProvider).removeMemberFromGroup(
            widget.chatId,
            me.uid,
            memberId,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Anggota berhasil dikeluarkan.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAction = false);
    }
  }

  Future<void> _toggleAdmin(String memberId, bool isCurrentlyAdmin) async {
    final me = ref.read(firebaseAuthProvider).currentUser;
    if (me == null) return;

    setState(() => _loadingAction = true);
    try {
      await ref.read(chatRepositoryProvider).toggleAdminStatus(
            widget.chatId,
            me.uid,
            memberId,
            !isCurrentlyAdmin,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCurrentlyAdmin
                  ? 'Peran admin dicabut.'
                  : 'Anggota dijadikan admin.',
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAction = false);
    }
  }

  Future<void> _leaveGroup() async {
    final me = ref.read(firebaseAuthProvider).currentUser;
    if (me == null) return;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Keluar Grup', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Apakah Anda yakin ingin keluar dari grup ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('Keluar'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    setState(() => _loadingAction = true);
    try {
      await ref.read(chatRepositoryProvider).leaveGroup(widget.chatId, me.uid);
      if (mounted) {
        context.go('/home');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _loadingAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final chatAsync = ref.watch(chatDetailProvider(widget.chatId));
    final currentUser = ref.watch(firebaseAuthProvider).currentUser;
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Informasi Grup', style: TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: chatAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, stack) => Center(child: Text('Error: $err')),
        data: (chat) {
          if (chat == null) {
            return const Center(child: Text('Grup tidak ditemukan.'));
          }

          final isMeAdmin = chat.adminIds.contains(currentUser?.uid);
          final memberIds = chat.memberIds;

          return Stack(
            children: [
              ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Group Header (Avatar + Title)
                  Center(
                    child: Column(
                      children: [
                        CircleAvatar(
                          radius: 50,
                          backgroundColor: const Color(0xFFFFE184),
                          backgroundImage: chat.groupPhotoUrl != null &&
                                  chat.groupPhotoUrl!.isNotEmpty
                              ? NetworkImage(chat.groupPhotoUrl!)
                              : null,
                          child: chat.groupPhotoUrl == null ||
                                  chat.groupPhotoUrl!.isEmpty
                              ? const Icon(Icons.group, size: 50, color: Color(0xFF505050))
                              : null,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          chat.title ?? 'Group Chat',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${memberIds.length} Anggota',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Admin Actions Header & Search Button
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Daftar Anggota',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (isMeAdmin)
                        IconButton.filledTonal(
                          icon: Icon(
                            _showAddMemberSection
                                ? Icons.close
                                : Icons.person_add_alt_1_outlined,
                            size: 20,
                          ),
                          onPressed: () {
                            setState(() {
                              _showAddMemberSection = !_showAddMemberSection;
                              _searchResults.clear();
                              _searchController.clear();
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Expanded Inline Add Member Section
                  if (isMeAdmin && _showAddMemberSection) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  decoration: const InputDecoration(
                                    labelText: 'Cari Username',
                                    hintText: 'Masukkan nama pengguna...',
                                    isDense: true,
                                  ),
                                  onSubmitted: (_) => _searchUsers(memberIds),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filled(
                                icon: _searching
                                    ? const SizedBox(
                                        width: 18,
                                        height: 18,
                                        child: CircularProgressIndicator(
                                            strokeWidth: 2, color: Colors.white),
                                      )
                                    : const Icon(Icons.search, size: 18),
                                onPressed: () => _searchUsers(memberIds),
                              ),
                            ],
                          ),
                          if (_searchResults.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxHeight: 200),
                              child: ListView.separated(
                                shrinkWrap: true,
                                itemCount: _searchResults.length,
                                separatorBuilder: (_, __) => const Divider(height: 1),
                                itemBuilder: (context, index) {
                                  final user = _searchResults[index];
                                  return ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    leading: CircleAvatar(
                                      backgroundImage: user.photoUrl != null &&
                                              user.photoUrl!.isNotEmpty
                                          ? NetworkImage(user.photoUrl!)
                                          : null,
                                      child: user.photoUrl == null ||
                                              user.photoUrl!.isEmpty
                                          ? Text(user.displayName.isNotEmpty
                                              ? user.displayName[0].toUpperCase()
                                              : '?')
                                          : null,
                                    ),
                                    title: Text(user.displayName,
                                        style: const TextStyle(fontWeight: FontWeight.bold)),
                                    subtitle: Text(user.mention),
                                    trailing: TextButton.icon(
                                      onPressed: () => _addMember(user.uid),
                                      icon: const Icon(Icons.add, size: 16),
                                      label: const Text('Tambah'),
                                    ),
                                  );
                                },
                              ),
                            ),
                          ] else if (_searchController.text.isNotEmpty && !_searching) ...[
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 12),
                              child: Text(
                                'Pengguna tidak ditemukan atau sudah bergabung.',
                                style: TextStyle(fontSize: 12, color: Colors.grey),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  // Members List
                  Card(
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                      side: BorderSide(color: theme.colorScheme.outlineVariant, width: 0.5),
                    ),
                    child: ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: memberIds.length,
                      separatorBuilder: (_, __) => const Divider(height: 1),
                      itemBuilder: (context, index) {
                        final memberId = memberIds[index];
                        final isTargetAdmin = chat.adminIds.contains(memberId);
                        final isMeTarget = memberId == currentUser?.uid;

                        // Retrieve user details reactively
                        final userProfileAsync = ref.watch(userProfileProvider(memberId));

                        return userProfileAsync.when(
                          loading: () => const ListTile(
                            title: SizedBox(
                              height: 14,
                              child: LinearProgressIndicator(),
                            ),
                          ),
                          error: (e, __) => ListTile(title: Text('Error loading user $memberId')),
                          data: (user) {
                            if (user == null) {
                              return const ListTile(title: Text('Pengguna tidak diketahui'));
                            }

                            return ListTile(
                              leading: CircleAvatar(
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
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      isMeTarget ? '${user.displayName} (Anda)' : user.displayName,
                                      style: TextStyle(
                                        fontWeight: isMeTarget
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                  if (isTargetAdmin)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                          horizontal: 8, vertical: 2),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFFE184).withValues(alpha: 0.3),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: const Text(
                                        'Admin',
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: Color(0xFF8A6C00),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              subtitle: Text(user.mention),
                              trailing: isMeAdmin && !isMeTarget
                                  ? PopupMenuButton<String>(
                                      onSelected: (val) {
                                        if (val == 'remove') {
                                          _removeMember(memberId);
                                        } else if (val == 'toggle_admin') {
                                          _toggleAdmin(memberId, isTargetAdmin);
                                        }
                                      },
                                      itemBuilder: (context) => [
                                        PopupMenuItem(
                                          value: 'toggle_admin',
                                          child: Text(isTargetAdmin
                                              ? 'Hapus dari Admin'
                                              : 'Jadikan Admin'),
                                        ),
                                        const PopupMenuItem(
                                          value: 'remove',
                                          child: Text(
                                            'Keluarkan Anggota',
                                            style: TextStyle(color: Colors.red),
                                          ),
                                        ),
                                      ],
                                    )
                                  : null,
                            );
                          },
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 32),

                  // Leave Group Button
                  ElevatedButton.icon(
                    onPressed: _loadingAction ? null : _leaveGroup,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: theme.colorScheme.errorContainer,
                      foregroundColor: theme.colorScheme.onErrorContainer,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    icon: const Icon(Icons.exit_to_app),
                    label: const Text('Keluar dari Grup', style: TextStyle(fontWeight: FontWeight.bold)),
                  ),
                ],
              ),
              if (_loadingAction)
                Container(
                  color: Colors.black12,
                  child: const Center(
                    child: CircularProgressIndicator(),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
