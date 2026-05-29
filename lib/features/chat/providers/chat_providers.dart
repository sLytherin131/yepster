import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/e2ee_service.dart';
import '../../auth/providers/auth_providers.dart';
import '../data/chat_repository.dart';
import '../models/chat_model.dart';
import '../models/message_model.dart';

final chatRepositoryProvider = Provider<ChatRepository>((ref) {
  return ChatRepository(
    e2eeService: ref.watch(e2eeServiceProvider),
    userRepository: ref.watch(userRepositoryProvider),
  );
});

final userChatsProvider = StreamProvider<List<ChatModel>>((ref) {
  final user = ref.watch(firebaseAuthProvider).currentUser;
  if (user == null) {
    return Stream.value([]);
  }
  return ref.read(chatRepositoryProvider).watchChats(user.uid);
});

final chatMessagesProvider =
    StreamProvider.family<List<MessageModel>, String>((ref, chatId) {
  final user = ref.watch(firebaseAuthProvider).currentUser;
  if (user == null) return Stream.value([]);
  return ref.read(chatRepositoryProvider).watchMessages(chatId, user.uid);
});
