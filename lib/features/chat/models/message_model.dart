import 'package:cloud_firestore/cloud_firestore.dart';

class MessageModel {
  const MessageModel({
    required this.id,
    required this.senderId,
    required this.type,
    this.text,
    this.mediaUrl,
    this.billId,
    this.createdAt,
  });

  final String id;
  final String senderId;
  final String type; // 'text', 'image', 'bill'
  final String? text;
  final String? mediaUrl;
  final String? billId;
  final DateTime? createdAt;

  MessageModel copyWith({
    String? id,
    String? senderId,
    String? type,
    String? text,
    String? mediaUrl,
    String? billId,
    DateTime? createdAt,
  }) {
    return MessageModel(
      id: id ?? this.id,
      senderId: senderId ?? this.senderId,
      type: type ?? this.type,
      text: text ?? this.text,
      mediaUrl: mediaUrl ?? this.mediaUrl,
      billId: billId ?? this.billId,
      createdAt: createdAt ?? this.createdAt,
    );
  }

  factory MessageModel.fromFirestore(DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data() ?? {};
    final created = data['createdAt'];
    return MessageModel(
      id: doc.id,
      senderId: data['senderId'] as String? ?? '',
      type: data['type'] as String? ?? 'text',
      text: data['text'] as String?,
      mediaUrl: data['mediaUrl'] as String?,
      billId: data['billId'] as String?,
      createdAt: created is Timestamp ? created.toDate() : null,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'senderId': senderId,
      'type': type,
      if (text != null) 'text': text,
      if (mediaUrl != null) 'mediaUrl': mediaUrl,
      if (billId != null) 'billId': billId,
      if (createdAt != null) 'createdAt': Timestamp.fromDate(createdAt!),
    };
  }
}
