import 'package:cloud_firestore/cloud_firestore.dart';

class ChatRoomModel {
  final String chatId;
  final String? chatName;
  final String? chatAvatarUrl;
  final bool isGroup;
  final List<String> members;
  final String lastMessage;
  final Timestamp updatedAt;

  ChatRoomModel({
    required this.chatId,
    this.chatName,
    this.chatAvatarUrl,
    required this.isGroup,
    required this.members,
    required this.lastMessage,
    required this.updatedAt,
  });

  factory ChatRoomModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return ChatRoomModel(
      chatId: doc.id,
      chatName: data['chatName'],
      chatAvatarUrl: data['chatAvatarUrl'],
      isGroup: data['isGroup'] ?? false,
      members: List<String>.from(data['members'] ?? []),
      lastMessage: data['lastMessage'] ?? '',
      updatedAt: data['updatedAt'] ?? Timestamp.now(),
    );
  }
}