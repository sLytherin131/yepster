import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cryptography/cryptography.dart';

import '../../../core/security/e2ee_service.dart';
import '../../../shared/repositories/user_repository.dart';
import '../models/chat_model.dart';
import '../models/message_model.dart';

class ChatRepository {
  ChatRepository({
    required this.e2eeService,
    required this.userRepository,
    FirebaseFirestore? firestore,
  }) : _firestore = firestore ?? FirebaseFirestore.instance;

  final E2eeService e2eeService;
  final UserRepository userRepository;
  final FirebaseFirestore _firestore;
  
  // Cache for decrypted keys to speed up message rendering and sending
  final Map<String, SecretKey> _groupKeyCache = {};
  final Map<String, String> _otherPubKeyCache = {};

  CollectionReference<Map<String, dynamic>> get _chats =>
      _firestore.collection('chats');

  /// Creates a deterministic ID for direct chats so that (A, B) always yields the same ID.
  String _getDirectChatId(String uid1, String uid2) {
    final ids = [uid1, uid2]..sort();
    return '${ids[0]}_${ids[1]}';
  }

  Future<String> createOrGetDirectChat(String myId, String otherId) async {
    final chatId = _getDirectChatId(myId, otherId);
    await _chats.doc(chatId).set({
      'type': 'direct',
      'memberIds': [myId, otherId],
      // We don't update 'updatedAt' here so we don't overwrite existing chat's timestamp unnecessarily
      // It will be updated when a message is sent.
    }, SetOptions(merge: true));
    return chatId;
  }

  Future<String> createGroupChat({
    required String creatorId,
    required String title,
    required List<String> memberIds,
    String? groupPhotoUrl,
  }) async {
    final allMembers = {creatorId, ...memberIds}.toList();
    
    // Fetch public keys before transaction
    final pubKeys = <String, String>{};
    for (final uid in allMembers) {
      final user = await userRepository.getUser(uid);
      if (user?.publicKey == null) {
        throw Exception('User ${user?.displayName ?? uid} has not activated their E2EE security key.');
      }
      pubKeys[uid] = user!.publicKey!;
    }

    final chatRef = _chats.doc();
    final chatId = chatRef.id;
    final groupKey = await e2eeService.generateGroupKey();
    
    // Encrypt for each
    final encryptedKeys = <String, String>{};
    for (final uid in allMembers) {
      encryptedKeys[uid] = await e2eeService.encryptGroupKeyForUser(groupKey, pubKeys[uid]!);
    }
    
    await _firestore.runTransaction((tx) async {
      tx.set(chatRef, {
        'type': 'group',
        'title': title.trim(),
        if (groupPhotoUrl != null) 'groupPhotoUrl': groupPhotoUrl,
        'adminIds': [creatorId],
        'memberIds': allMembers,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      for (final uid in allMembers) {
        tx.set(chatRef.collection('keys').doc(uid), {
          'encryptedKey': encryptedKeys[uid],
          'encryptedBy': creatorId,
        });
      }
    });
    
    return chatId;
  }

  Stream<List<ChatModel>> watchChats(String userId) {
    return _chats
        .where('memberIds', arrayContains: userId)
        .orderBy('updatedAt', descending: true)
        .snapshots()
        .map((snapshot) {
      return snapshot.docs.map((doc) => ChatModel.fromFirestore(doc)).toList();
    });
  }

  Stream<List<MessageModel>> watchMessages(String chatId, String myUid) {
    return _chats
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots()
        .asyncMap((snapshot) async {
      
      final chatDoc = await _chats.doc(chatId).get();
      if (!chatDoc.exists) return [];
      final chat = ChatModel.fromFirestore(chatDoc);

      String? otherPubKey;
      SecretKey? groupKey;

      if (chat.type == 'direct') {
        if (_otherPubKeyCache.containsKey(chatId)) {
          otherPubKey = _otherPubKeyCache[chatId];
        } else {
          final otherUid = chat.memberIds.firstWhere(
            (id) => id != myUid,
            orElse: () => myUid,
          );
          final otherUser = await userRepository.getUser(otherUid);
          otherPubKey = otherUser?.publicKey;
          if (otherPubKey != null) {
            _otherPubKeyCache[chatId] = otherPubKey;
          }
        }
      } else if (chat.type == 'group') {
        if (_groupKeyCache.containsKey(chatId)) {
          groupKey = _groupKeyCache[chatId];
        } else {
          final keyDoc = await _chats.doc(chatId).collection('keys').doc(myUid).get();
          if (keyDoc.exists) {
            final encKey = keyDoc.data()?['encryptedKey'] as String?;
            final encBy = keyDoc.data()?['encryptedBy'] as String?;
            if (encKey != null && encBy != null) {
              final senderUser = await userRepository.getUser(encBy);
              if (senderUser?.publicKey != null) {
                try {
                  groupKey = await e2eeService.decryptGroupKeyFromUser(encKey, senderUser!.publicKey!);
                  _groupKeyCache[chatId] = groupKey;
                } catch (e) {
                  // Cannot decrypt key
                }
              }
            }
          }
        }
      }

      final messages = <MessageModel>[];
      for (var doc in snapshot.docs) {
        final msg = MessageModel.fromFirestore(doc);
        if (msg.type == 'text' && msg.text != null && msg.text!.isNotEmpty) {
          if (chat.type == 'direct' && otherPubKey != null) {
            try {
              final decrypted = await e2eeService.decryptDirectMessage(
                msg.text!,
                otherPubKey,
              );
              messages.add(msg.copyWith(text: decrypted));
            } catch (e) {
              messages.add(msg.copyWith(text: '🔒 [Encrypted message]'));
            }
          } else if (chat.type == 'group' && groupKey != null) {
            try {
              final decrypted = await e2eeService.decryptGroupMessage(
                msg.text!,
                groupKey,
              );
              messages.add(msg.copyWith(text: decrypted));
            } catch (e) {
              messages.add(msg.copyWith(text: '🔒 [Encrypted group message]'));
            }
          } else {
            messages.add(msg);
          }
        } else {
          messages.add(msg);
        }
      }
      return messages;
    });
  }

  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String text,
  }) async {
    final chatRef = _chats.doc(chatId);
    final messagesRef = chatRef.collection('messages');

    final chatDoc = await chatRef.get();
    if (!chatDoc.exists) throw Exception('Chat not found');
    final chat = ChatModel.fromFirestore(chatDoc);

    String encryptedText = text.trim();

    if (chat.type == 'direct') {
      String? otherPubKey = _otherPubKeyCache[chatId];
      if (otherPubKey == null) {
        final otherUid = chat.memberIds.firstWhere(
          (id) => id != senderId,
          orElse: () => senderId,
        );
        final otherUser = await userRepository.getUser(otherUid);
        otherPubKey = otherUser?.publicKey;
        if (otherPubKey != null) {
          _otherPubKeyCache[chatId] = otherPubKey;
        }
      }
      
      if (otherPubKey == null) {
        throw Exception('Recipient has not activated their security key.');
      }
      encryptedText = await e2eeService.encryptDirectMessage(
        text.trim(),
        otherPubKey,
      );
    } else if (chat.type == 'group') {
      SecretKey? groupKey = _groupKeyCache[chatId];
      if (groupKey == null) {
        final keyDoc = await chatRef.collection('keys').doc(senderId).get();
        if (keyDoc.exists) {
          final encKey = keyDoc.data()?['encryptedKey'] as String?;
          final encBy = keyDoc.data()?['encryptedBy'] as String?;
          if (encKey != null && encBy != null) {
            final senderUser = await userRepository.getUser(encBy);
            if (senderUser?.publicKey != null) {
              try {
                groupKey = await e2eeService.decryptGroupKeyFromUser(encKey, senderUser!.publicKey!);
                _groupKeyCache[chatId] = groupKey;
              } catch (e) {
                throw Exception('Failed to decrypt group key. You may not be able to send messages.');
              }
            }
          }
        }
      }
      
      if (groupKey == null) {
        throw Exception('Failed to retrieve group key.');
      }
      encryptedText = await e2eeService.encryptGroupMessage(text.trim(), groupKey);
    }

    await _firestore.runTransaction((tx) async {
      final newMessageRef = messagesRef.doc();
      tx.set(newMessageRef, {
        'senderId': senderId,
        'type': 'text',
        'text': encryptedText,
        'createdAt': FieldValue.serverTimestamp(),
      });

      tx.update(chatRef, {
        'lastMessage': encryptedText,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<SecretKey> _getGroupKey(String chatId, String myUid) async {
    if (_groupKeyCache.containsKey(chatId)) {
      return _groupKeyCache[chatId]!;
    }
    final keyDoc = await _chats.doc(chatId).collection('keys').doc(myUid).get();
    if (!keyDoc.exists) {
      throw Exception('Key document for your user does not exist.');
    }
    final encKey = keyDoc.data()?['encryptedKey'] as String?;
    final encBy = keyDoc.data()?['encryptedBy'] as String?;
    if (encKey == null || encBy == null) {
      throw Exception('Encrypted key details missing.');
    }
    final senderUser = await userRepository.getUser(encBy);
    if (senderUser?.publicKey == null) {
      throw Exception('Creator public key is missing.');
    }
    final groupKey = await e2eeService.decryptGroupKeyFromUser(encKey, senderUser!.publicKey!);
    _groupKeyCache[chatId] = groupKey;
    return groupKey;
  }

  Future<void> addMemberToGroup(String chatId, String adminId, String newMemberId) async {
    final newUser = await userRepository.getUser(newMemberId);
    if (newUser?.publicKey == null) {
      throw Exception('Pengguna baru belum mengaktifkan kunci keamanan E2EE.');
    }
    
    final groupKey = await _getGroupKey(chatId, adminId);
    final encryptedKey = await e2eeService.encryptGroupKeyForUser(groupKey, newUser!.publicKey!);
    
    final chatRef = _chats.doc(chatId);
    await _firestore.runTransaction((tx) async {
      final chatSnap = await tx.get(chatRef);
      if (!chatSnap.exists) throw Exception('Grup tidak ditemukan.');
      final adminIds = List<String>.from(chatSnap.data()?['adminIds'] ?? []);
      if (!adminIds.contains(adminId)) {
        throw Exception('Hanya admin yang dapat menambah anggota.');
      }
      
      final currentMembers = List<String>.from(chatSnap.data()?['memberIds'] ?? []);
      if (currentMembers.contains(newMemberId)) {
        throw Exception('Pengguna sudah menjadi anggota grup.');
      }
      
      currentMembers.add(newMemberId);
      tx.update(chatRef, {
        'memberIds': currentMembers,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      tx.set(chatRef.collection('keys').doc(newMemberId), {
        'encryptedKey': encryptedKey,
        'encryptedBy': adminId,
      });
    });
  }

  Future<void> removeMemberFromGroup(String chatId, String adminId, String targetMemberId) async {
    if (adminId == targetMemberId) {
      throw Exception('Tidak bisa mengeluarkan diri sendiri. Gunakan fitur keluar grup.');
    }
    final chatRef = _chats.doc(chatId);
    await _firestore.runTransaction((tx) async {
      final chatSnap = await tx.get(chatRef);
      if (!chatSnap.exists) throw Exception('Grup tidak ditemukan.');
      final adminIds = List<String>.from(chatSnap.data()?['adminIds'] ?? []);
      if (!adminIds.contains(adminId)) {
        throw Exception('Hanya admin yang dapat mengeluarkan anggota.');
      }
      
      final currentMembers = List<String>.from(chatSnap.data()?['memberIds'] ?? []);
      if (!currentMembers.contains(targetMemberId)) {
        throw Exception('Pengguna bukan anggota grup.');
      }
      
      currentMembers.remove(targetMemberId);
      final newAdminIds = List<String>.from(adminIds)..remove(targetMemberId);
      
      tx.update(chatRef, {
        'memberIds': currentMembers,
        'adminIds': newAdminIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      tx.delete(chatRef.collection('keys').doc(targetMemberId));
    });
  }

  Future<void> toggleAdminStatus(String chatId, String adminId, String targetMemberId, bool shouldBeAdmin) async {
    final chatRef = _chats.doc(chatId);
    await _firestore.runTransaction((tx) async {
      final chatSnap = await tx.get(chatRef);
      if (!chatSnap.exists) throw Exception('Grup tidak ditemukan.');
      final adminIds = List<String>.from(chatSnap.data()?['adminIds'] ?? []);
      if (!adminIds.contains(adminId)) {
        throw Exception('Hanya admin yang dapat mengelola peran admin.');
      }
      
      if (!shouldBeAdmin && adminIds.length <= 1 && adminIds.contains(targetMemberId)) {
        throw Exception('Grup harus memiliki minimal satu admin.');
      }
      
      final newAdminIds = List<String>.from(adminIds);
      if (shouldBeAdmin) {
        if (!newAdminIds.contains(targetMemberId)) {
          newAdminIds.add(targetMemberId);
        }
      } else {
        newAdminIds.remove(targetMemberId);
      }
      
      tx.update(chatRef, {
        'adminIds': newAdminIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> leaveGroup(String chatId, String userId) async {
    final chatRef = _chats.doc(chatId);
    await _firestore.runTransaction((tx) async {
      final chatSnap = await tx.get(chatRef);
      if (!chatSnap.exists) throw Exception('Grup tidak ditemukan.');
      
      final currentMembers = List<String>.from(chatSnap.data()?['memberIds'] ?? []);
      if (!currentMembers.contains(userId)) {
        throw Exception('Anda bukan anggota grup ini.');
      }
      
      currentMembers.remove(userId);
      final adminIds = List<String>.from(chatSnap.data()?['adminIds'] ?? []);
      final newAdminIds = List<String>.from(adminIds)..remove(userId);
      
      if (adminIds.contains(userId) && newAdminIds.isEmpty && currentMembers.isNotEmpty) {
        newAdminIds.add(currentMembers.first);
      }
      
      tx.update(chatRef, {
        'memberIds': currentMembers,
        'adminIds': newAdminIds,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      
      tx.delete(chatRef.collection('keys').doc(userId));
    });
  }
}
