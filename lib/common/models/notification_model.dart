import 'package:cloud_firestore/cloud_firestore.dart';

enum NotificationType {
  likePost,
  commentPost,
  replyComment,
  friendRequest,
  acceptFriend,
  systemWarning,
  unknown
}

class NotificationModel {
  final String notificationId;
  final NotificationType type;
  final bool read;
  final Timestamp createdAt;

  final String? fromUserId;
  final String? fromUsername;
  final String? fromAvatarUrl;
  final String? postId;
  final String? postContentSnippet;
  final String? commentId;
  final String? commentContentSnippet;

  final String? title;
  final String? body;

  NotificationModel({
    required this.notificationId,
    required this.type,
    required this.read,
    required this.createdAt,
    // Trường optional
    this.fromUserId,
    this.fromUsername,
    this.fromAvatarUrl,
    this.postId,
    this.postContentSnippet,
    this.commentId,
    this.commentContentSnippet,
    this.title,
    this.body,
  });

  factory NotificationModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    NotificationType parsedType;
    switch (data['type'] as String?) {
      case 'likePost':
      case 'like_post':
        parsedType = NotificationType.likePost;
        break;
      case 'commentPost':
      case 'comment_post':
        parsedType = NotificationType.commentPost;
        break;
      case 'replyComment':
      case 'reply_comment':
        parsedType = NotificationType.replyComment;
        break;
      case 'friendRequest':
      case 'friend_request':
        parsedType = NotificationType.friendRequest;
        break;
      case 'acceptFriend':
      case 'accept_friend':
        parsedType = NotificationType.acceptFriend;
        break;
      case 'systemWarning':
        parsedType = NotificationType.systemWarning;
        break;
      default:
        parsedType = NotificationType.unknown;
    }

    return NotificationModel(
      notificationId: doc.id,
      type: parsedType,
      read: data['read'] ?? false,
      createdAt: data['createdAt'] ?? Timestamp.now(),
      // --- Dữ liệu tương tác ---
      fromUserId: data['fromUserId'],
      fromUsername: data['fromUsername'] ?? 'Ai đó',
      fromAvatarUrl: data['fromAvatarUrl'],
      postId: data['postId'],
      postContentSnippet: data['postContentSnippet'],
      commentId: data['commentId'],
      commentContentSnippet: data['commentContentSnippet'],
      // --- Dữ liệu hệ thống ---
      title: data['title'],
      body: data['body'],
    );
  }

  // Hàm tiện ích để tạo nội dung thông báo
  String get message {
    switch (type) {
      case NotificationType.likePost:
        return '$fromUsername đã thích bài viết của bạn.';
      case NotificationType.commentPost:
        return '$fromUsername đã bình luận về bài viết của bạn: "${commentContentSnippet ?? '...'}"';
      case NotificationType.replyComment:
        return '$fromUsername đã trả lời bình luận của bạn: "${commentContentSnippet ?? '...'}"';
      case NotificationType.friendRequest:
        return '$fromUsername đã gửi cho bạn lời mời kết bạn.';
      case NotificationType.acceptFriend:
        return '$fromUsername đã chấp nhận lời mời kết bạn của bạn.';
      case NotificationType.systemWarning: // <-- THÊM CASE MỚI
        return body ?? 'Bạn có một cảnh cáo từ hệ thống.';
      default:
        return 'Bạn có thông báo mới.';
    }
  }

  // Hàm copyWith để dễ dàng cập nhật trạng thái 'read'
  NotificationModel copyWith({
    bool? read,
  }) {
    return NotificationModel(
      notificationId: notificationId,
      type: type,
      read: read ?? this.read,
      createdAt: createdAt,
      fromUserId: fromUserId,
      fromUsername: fromUsername,
      fromAvatarUrl: fromAvatarUrl,
      postId: postId,
      postContentSnippet: postContentSnippet,
      commentId: commentId,
      commentContentSnippet: commentContentSnippet,
      title: title,
      body: body,
    );
  }
}
