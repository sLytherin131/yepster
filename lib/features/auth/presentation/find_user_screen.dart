import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'package:go_router/go_router.dart';

import '../../../shared/models/yepster_user.dart';
import '../../chat/providers/chat_providers.dart';
import '../providers/auth_providers.dart';

class FindUserScreen extends ConsumerStatefulWidget {
  const FindUserScreen({super.key});

  static const routePath = '/find-user';
  static const routeName = 'find-user';

  @override
  ConsumerState<FindUserScreen> createState() => _FindUserScreenState();
}

class _FindUserScreenState extends ConsumerState<FindUserScreen> {
  final _queryController = TextEditingController();
  List<YepsterUser> _results = [];
  bool _loading = false;

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    var query = _queryController.text.trim().toLowerCase();
    
    // Require @ prefix for searching users
    if (!query.startsWith('@')) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please start with @ to search for a user ID (e.g. @john_doe).'),
        ),
      );
      return;
    }
    
    // Remove the @ for the actual search
    query = query.substring(1);
    
    if (query.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please type at least 2 characters after @ to search.'),
        ),
      );
      return;
    }

    setState(() => _loading = true);
    try {
      final repo = ref.read(userRepositoryProvider);
      final exact = await repo.findByUsername(query);
      final prefix = await repo.searchByUsernamePrefix(query);
      final merged = <String, YepsterUser>{};
      if (exact != null) {
        merged[exact.uid] = exact;
      }
      for (final u in prefix) {
        merged[u.uid] = u;
      }
      final me = ref.read(firebaseAuthProvider).currentUser?.uid;
      setState(() {
        _results = merged.values.where((u) => u.uid != me).toList();
      });
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Find Users')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _queryController,
                    decoration: const InputDecoration(
                      labelText: 'User ID',
                      hintText: '@john_doe',
                      prefixIcon: Icon(Icons.search),
                    ),
                    onSubmitted: (_) => _search(),
                  ),
                ),
                const SizedBox(width: 8),
                FilledButton(
                  onPressed: _loading ? null : _search,
                  child: _loading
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
          Expanded(
            child: _results.isEmpty
                ? Center(
                    child: Text(
                      _loading
                          ? 'Searching...'
                          : 'Search for friends by their unique @ID.',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  )
                : ListView.separated(
                    itemCount: _results.length,
                    separatorBuilder: (_, __) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final user = _results[index];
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
                          icon: const Icon(Icons.chat_bubble_outline),
                          onPressed: () async {
                            final me = ref.read(firebaseAuthProvider).currentUser?.uid;
                            if (me == null) return;
                            
                            final repo = ref.read(chatRepositoryProvider);
                            final chatId = await repo.createOrGetDirectChat(me, user.uid);
                            
                            if (context.mounted) {
                              context.push('/chat/$chatId');
                            }
                          },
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
