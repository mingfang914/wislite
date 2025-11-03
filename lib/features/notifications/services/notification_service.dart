import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/notification_model.dart';

class NotificationResult {
  final List<NotificationModel> notifications;
  final DocumentSnapshot? lastDoc;
  final bool hasMore;

  NotificationResult(
      {required this.notifications, this.lastDoc, required this.hasMore});
}

class NotificationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  String? get _currentUserId => _auth.currentUser?.uid;


  /// Gửi/Tạo một thông báo mới cho người dùng
  Future<void> sendNotification({
    required String toUserId, // ID người nhận
    required NotificationType type,
    String? title, // Tiêu đề (dùng cho systemWarning)
    String? body, // Nội dung (dùng cho systemWarning)
    String? fromUserId, // ID người gửi (nếu có)
    String? fromUsername, // Tên người gửi (nếu có)
    String? fromAvatarUrl, // Avatar người gửi (nếu có)
    String? postId, // ID bài viết liên quan (nếu có)
    String? commentContentSnippet, // Nội dung comment (nếu có)
  }) async {
    // if (toUserId == fromUserId) return;

    final userRef = _firestore.collection('users').doc(toUserId);
    final notifRef = userRef.collection('notifications').doc(); // Tạo ID mới

    // Chuẩn bị dữ liệu thông báo
    final notificationData = {
      'notificationId': notifRef.id,
      'createdAt': Timestamp.now(),
      'read': false,
      'type': type.name, // Lưu Enum dưới dạng String (vd: 'systemWarning')

      'fromUserId': fromUserId,
      'fromUsername': fromUsername,
      'fromAvatarUrl': fromAvatarUrl,
      'postId': postId,
      'commentContentSnippet': commentContentSnippet,
      'title': title,
      'body': body,
    };

    final batch = _firestore.batch();
    batch.set(notifRef, notificationData);
    batch.update(userRef, {'unreadNotificationCount': FieldValue.increment(1)});

    await batch.commit();
    print("Notification sent to $toUserId (type: ${type.name})");
  }


  /// Lấy stream số thông báo chưa đọc từ document user
  Stream<int> getUnreadCountStream(String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .map((snapshot) {
      if (!snapshot.exists) return 0;
      return (snapshot.data()?['unreadNotificationCount'] as int?) ?? 0;
    });
  }

  /// Lấy stream danh sách thông báo (trang đầu tiên)
  Stream<NotificationResult> getNotificationsStream(String userId,
      {required int limit}) {
    final query = _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .limit(limit);

    return query.snapshots().map((snapshot) {
      final notifications = snapshot.docs
          .map((doc) => NotificationModel.fromFirestore(doc))
          .toList();
      final lastDoc = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
      final hasMore = notifications.length == limit;
      return NotificationResult(
          notifications: notifications, lastDoc: lastDoc, hasMore: hasMore);
    });
  }

  /// Lấy trang thông báo tiếp theo (phân trang)
  Future<NotificationResult> getNotificationsNextPage(String userId,
      {required int limit, required DocumentSnapshot startAfterDoc}) async {
    final query = _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .orderBy('createdAt', descending: true)
        .startAfterDocument(startAfterDoc)
        .limit(limit);

    final snapshot = await query.get();
    final notifications =
    snapshot.docs.map((doc) => NotificationModel.fromFirestore(doc)).toList();
    final lastDoc = snapshot.docs.isNotEmpty ? snapshot.docs.last : null;
    final hasMore = notifications.length == limit;
    return NotificationResult(
        notifications: notifications, lastDoc: lastDoc, hasMore: hasMore);
  }

  /// Đánh dấu một thông báo là đã đọc (sử dụng Transaction)
  Future<void> markNotificationAsRead(String notificationId) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final userRef = _firestore.collection('users').doc(userId);
    final notifRef = userRef.collection('notifications').doc(notificationId);

    await _firestore.runTransaction((transaction) async {
      final notifDoc = await transaction.get(notifRef);
      if (!notifDoc.exists) return; // Notification đã bị xóa

      final bool wasUnread = (notifDoc.data()?['read'] as bool?) == false;

      // 1. Đánh dấu thông báo là đã đọc
      transaction.update(notifRef, {'read': true});

      // 2. Nếu nó chưa đọc, giảm unread count
      if (wasUnread) {
        transaction.update(
            userRef, {'unreadNotificationCount': FieldValue.increment(-1)});
      }
    });
  }

  /// Đánh dấu tất cả thông báo là đã đọc
  Future<void> markAllNotificationsAsRead() async {
    final userId = _currentUserId;
    if (userId == null) return;
    print("Marking all notifications as read for user $userId (client-side)...");

    final batch = _firestore.batch();
    final query = _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications')
        .where('read', isEqualTo: false);

    final snapshot = await query.get();
    if (snapshot.docs.isEmpty) {
      print("No unread notifications to mark.");
      return;
    }

    for (var doc in snapshot.docs) {
      batch.update(doc.reference, {'read': true});
    }

    final userRef = _firestore.collection('users').doc(userId);
    batch.update(userRef, {'unreadNotificationCount': 0});

    await batch.commit();
    print(
        "Marked ${snapshot.docs.length} notifications as read AND reset count (client-side).");
  }

  /// Xóa tất cả thông báo
  Future<void> deleteAllNotifications() async {
    final userId = _currentUserId;
    if (userId == null) return;
    print("Deleting ALL notifications for user $userId (client-side)...");

    final batch = _firestore.batch();
    final query = _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications');

    final snapshot = await query.get();
    if (snapshot.docs.isEmpty) {
      print("No notifications to delete.");
      return;
    }

    int count = 0;
    for (var doc in snapshot.docs) {
      if (count >= 499) break; // Giới hạn batch
      batch.delete(doc.reference);
      count++;
    }

    final userRef = _firestore.collection('users').doc(userId);
    batch.update(userRef, {'unreadNotificationCount': 0});

    await batch.commit();
    print("Deleted ${count} notifications and reset count.");
  }

  /// Xóa MỘT thông báo (sử dụng Transaction)
  Future<void> deleteNotification(String notificationId) async {
    final userId = _currentUserId;
    if (userId == null) return;

    final userRef = _firestore.collection('users').doc(userId);
    final notifRef = userRef.collection('notifications').doc(notificationId);

    await _firestore.runTransaction((transaction) async {
      final notifDoc = await transaction.get(notifRef);
      if (!notifDoc.exists) return; // Đã bị xóa

      final bool wasUnread = (notifDoc.data()?['read'] as bool?) == false;

      // 1. Xóa thông báo
      transaction.delete(notifRef);

      // 2. Nếu nó chưa đọc, giảm count
      if (wasUnread) {
        transaction.update(
            userRef, {'unreadNotificationCount': FieldValue.increment(-1)});
      }
    });
  }
}
