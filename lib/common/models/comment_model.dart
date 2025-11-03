import 'package:cloud_firestore/cloud_firestore.dart';

class CommentModel {
  final String commentId;
  final String postId;
  final String userId;
  final String username;
  final String? avatarUrl;
  final String content;
  final String? imageUrl;
  final Timestamp createdAt;
  final String? parentId;
  final int level;
  final int likeCount;
  final bool isDeleted;
  final Timestamp? editedAt;

  CommentModel({
    required this.commentId,
    required this.postId,
    required this.userId,
    required this.username,
    this.avatarUrl,
    required this.content,
    this.imageUrl,
    required this.createdAt,
    this.parentId,
    required this.level,
    required this.likeCount,
    this.isDeleted = false,
    this.editedAt,
  });

  factory CommentModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    List<String>? parsedHashtags;
    if (data.containsKey('hashtag') && data['hashtag'] is List) {
      List<dynamic> rawList = data['hashtag'] as List<dynamic>;
      parsedHashtags = rawList
          .whereType<String>()
          .toList();
      if (parsedHashtags.isEmpty) parsedHashtags = null;
    }


    return CommentModel(
      commentId: doc.id,
      postId: data['postId'] ?? '',
      userId: data['userId'] ?? '',
      username: data['username'] ?? 'Người dùng ẩn',
      avatarUrl: data['avatarUrl'],
      content: data['content'] ?? '',
      imageUrl: data['imageUrl'],
      createdAt: data['createdAt'] ?? Timestamp.now(),
      parentId: data['parentId'],
      level: data['level'] ?? 0,
      likeCount: data['likeCount'] ?? 0,
      isDeleted: data['isDeleted'] ?? false,
      editedAt: data['editedAt'] as Timestamp?,
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'postId': postId,
      'userId': userId,
      'username': username,
      'avatarUrl': avatarUrl,
      'content': content,
      'imageUrl': imageUrl,
      'createdAt': createdAt,
      'parentId': parentId,
      'level': level,
      'likeCount': likeCount,
      'isDeleted': isDeleted,
      'editedAt': editedAt,
    };
  }
}
