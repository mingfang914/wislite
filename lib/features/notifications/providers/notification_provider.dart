import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/common/models/notification_model.dart';
import 'package:wislite/features/notifications/services/notification_service.dart';

class NotificationProvider with ChangeNotifier {
  final NotificationService _service = NotificationService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  StreamSubscription? _authSubscription;
  StreamSubscription? _countSubscription;
  StreamSubscription? _listSubscription;

  List<NotificationModel> _notifications = [];
  int _unreadCount = 0;
  bool _isLoadingInitial = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  DocumentSnapshot? _lastDoc;
  String? _error;

  List<NotificationModel> get notifications => _notifications;
  int get unreadCount => _unreadCount;
  bool get isLoadingInitial => _isLoadingInitial;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get error => _error;

  NotificationProvider() {
    print("NotificationProvider initialized.");
    _listenToAuthChanges();
  }

  @override
  void dispose() {
    print("Disposing NotificationProvider...");
    _clearListenersAndData();
    super.dispose();
  }

  void _listenToAuthChanges() {
    _authSubscription?.cancel(); // Hủy listener cũ nếu có
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        print("NotificationProvider: User signed in (${user.uid}). Subscribing...");
        _subscribeToNotifications(user.uid);
      } else {
        print("NotificationProvider: User signed out. Clearing data...");
        _clearListenersAndData();
      }
    });
  }

  /// Bắt đầu lắng nghe count và danh sách notifications
  void _subscribeToNotifications(String userId) {
    _clearListenersAndData(); // Dọn dẹp trước khi đăng ký mới

    _isLoadingInitial = true;
    _hasMore = true;
    _lastDoc = null;
    _error = null;
    notifyListeners();

    // Lắng nghe Unread Count
    _countSubscription = _service.getUnreadCountStream(userId).listen(
            (count) {
          _unreadCount = count;
          print("Unread count updated: $_unreadCount");
          notifyListeners();
        },
        onError: (err) {
          print("Error listening unread count: $err");
          _unreadCount = 0;
          if(hasListeners) notifyListeners();
        }
    );

    // Lắng nghe Trang đầu Notifications
    _listSubscription = _service.getNotificationsStream(userId, limit: 15).listen(
            (result) {
          _notifications = result.notifications;
          _lastDoc = result.lastDoc;
          _hasMore = result.hasMore;
          _isLoadingInitial = false;
          _error = null;
          print("Initial notifications loaded: ${_notifications.length}, hasMore: $_hasMore");
          notifyListeners();
        },
        onError: (err) {
          print("Error listening notifications: $err");
          _isLoadingInitial = false;
          _error = "Không thể tải thông báo.";
          _notifications = [];
          if(hasListeners) notifyListeners();
        }
    );
  }

  /// Tải thêm thông báo (phân trang)
  Future<void> loadMoreNotifications() async {
    final userId = _auth.currentUser?.uid;
    if (_isLoadingMore || !_hasMore || _lastDoc == null || userId == null) return;

    _isLoadingMore = true;
    notifyListeners();
    print("Loading more notifications...");

    try {
      final result = await _service.getNotificationsNextPage(
          userId,
          limit: 15,
          startAfterDoc: _lastDoc!
      );
      if (!hasListeners) return;

      _notifications.addAll(result.notifications); // Thêm vào danh sách hiện tại
      _lastDoc = result.lastDoc;
      _hasMore = result.hasMore;
      _error = null;
    } catch (e) {
      print("Error loading more notifications: $e");
      if (!hasListeners) return;
      _error = "Không thể tải thêm.";
    } finally {
      if (hasListeners) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  /// Đánh dấu một thông báo là đã đọc
  Future<void> markAsRead(String notificationId) async {
    try {
      await _service.markNotificationAsRead(notificationId);
    } catch(e) {
      print("Error marking notification as read: $e");
    }
  }

  /// Đánh dấu tất cả là đã đọc
  Future<void> markAllAsRead() async {
    try {
      await _service.markAllNotificationsAsRead();
    } catch(e) {
      print("Error marking all as read: $e");
    }
  }

  /// Xóa tất cả thông báo
  Future<void> clearAllNotifications() async {
    try {
      await _service.deleteAllNotifications();
    } catch(e) {
      print("Error clearing all notifications: $e");
      // Ném lỗi ra để UI hiển thị SnackBar
      throw Exception("Không thể xóa thông báo: $e");
    }
  }

  /// Xóa MỘT thông báo
  Future<void> deleteNotification(String notificationId) async {
    try {
      await _service.deleteNotification(notificationId);
    } catch (e) {
      print("Error deleting notification from service: $e");
      // Ném lỗi ra để UI (Dismissible) hiển thị SnackBar
      throw Exception("Không thể xóa thông báo: $e");
    }
  }


  /// Dọn dẹp listeners và data
  void _clearListenersAndData() {
    _countSubscription?.cancel();
    _countSubscription = null;
    _listSubscription?.cancel();
    _listSubscription = null;
    _notifications = [];
    _unreadCount = 0;
    _isLoadingInitial = false;
    _isLoadingMore = false;
    _hasMore = true;
    _lastDoc = null;
    _error = null;
    if (hasListeners) notifyListeners();
  }
}

