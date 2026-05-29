import 'package:cloud_firestore/cloud_firestore.dart';

class ChatModel {
  const ChatModel({
    required this.id,
    required this.type,
    required this.memberIds,
    this.title,
    this.groupPhotoUrl,
    this.adminIds = const [],
    this.lastMessage,
    this.updatedAt,
  });

  final String id;
  final String type; // 'direct' or 'group'
  final List<String> memberIds;
  final String? title; // acts as groupName for groups
  final String? groupPhotoUrl;
  final List<String> adminIds;
  final String? lastMessage;
  final DateTime? updatedAt;

  factory ChatModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final updated = data['updatedAt'];
    return ChatModel(
      id: doc.id,
      type: data['type'] as String? ?? 'direct',
      memberIds: List<String>.from(data['memberIds'] ?? []),
      title: data['title'] as String?,
      groupPhotoUrl: data['groupPhotoUrl'] as String?,
      adminIds: List<String>.from(data['adminIds'] ?? []),
      lastMessage: data['lastMessage'] as String?,
      updatedAt: updated is Timestamp ? updated.toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'type': type,
      'memberIds': memberIds,
      if (title != null) 'title': title,
      if (groupPhotoUrl != null) 'groupPhotoUrl': groupPhotoUrl,
      if (adminIds.isNotEmpty) 'adminIds': adminIds,
      if (lastMessage != null) 'lastMessage': lastMessage,
      if (updatedAt != null) 'updatedAt': Timestamp.fromDate(updatedAt!),
    };
  }
}
