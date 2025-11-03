import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/chat_room_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/chat/services/chat_service.dart';
import 'package:wislite/features/friends/services/friends_service.dart';

class ChatProvider with ChangeNotifier {
  final ChatService _chatService = ChatService();
  final FriendsService _friendsService = FriendsService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // State
  StreamSubscription? _chatRoomsSubscription;
  List<ChatRoomModel> _chatRooms = [];
  List<UserModel> _friendsList = [];
  bool _isLoadingFriends = false;
  bool _isLoading = false;

  // Getters
  List<ChatRoomModel> get chatRooms => _chatRooms;
  List<UserModel> get friendsList => _friendsList;
  bool get isLoadingFriends => _isLoadingFriends;
  bool get isLoading => _isLoading;

  // Listener cho Auth State
  StreamSubscription? _authSubscription;

  ChatProvider() {
    print("ChatProvider initialized. Listening to auth changes...");
    _listenToAuthChanges(); // Bắt đầu lắng nghe Auth
    // Không tải dữ liệu ngay lập tức, chờ auth listener xử lý
  }

  @override
  void dispose() {
    print("Disposing ChatProvider...");
    _authSubscription?.cancel(); // Hủy lắng nghe auth
    _clearData(); // Dọn dẹp khi provider bị hủy
    super.dispose();
  }

  /// Lắng nghe thay đổi trạng thái đăng nhập
  void _listenToAuthChanges() {
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        // Người dùng đã đăng nhập hoặc vừa đăng nhập
        print("ChatProvider: User detected (${user.uid}). Loading data...");
        loadDataForUser(); // Tải dữ liệu cho người dùng hiện tại
      } else {
        // Người dùng đã đăng xuất
        print("ChatProvider: User signed out. Clearing data...");
        _clearData(); // Xóa dữ liệu cũ
      }
    });
  }

  /// Tải tất cả dữ liệu cần thiết cho người dùng hiện tại
  Future<void> loadDataForUser() async {
    // Kiểm tra xem có người dùng đăng nhập không
    if (_auth.currentUser == null) {
      print("ChatProvider: Attempted to load data but no user logged in.");
      _clearData(); // Đảm bảo dữ liệu trống
      return;
    }

    _isLoading = true;
    _isLoadingFriends = true; // Bật cờ loading
    notifyListeners();

    // Hủy stream cũ (nếu có) trước khi tạo stream mới
    await _chatRoomsSubscription?.cancel();

    // Bắt đầu lắng nghe danh sách chat rooms mới
    _chatRoomsSubscription = _chatService.getChatRoomsStream().listen(
          (snapshot) {
        _chatRooms = snapshot.docs.map((doc) => ChatRoomModel.fromFirestore(doc)).toList();
        _isLoading = false; // Tắt loading chung khi có dữ liệu chat
        notifyListeners();
      },
      onError: (error) {
        print("ChatProvider: Error listening to chat rooms: $error");
        _isLoading = false;
        _chatRooms = []; // Xóa dữ liệu nếu lỗi
        notifyListeners();
      },
    );

    // Tải danh sách bạn bè
    try {
      _friendsList = await _friendsService.getFriendsList();
    } catch(e) {
      print("ChatProvider: Error loading friends list: $e");
      _friendsList = []; // Xóa dữ liệu nếu lỗi
    } finally {
      _isLoadingFriends = false; // Tắt loading bạn bè
      notifyListeners();
    }

    // Đảm bảo phòng chat AI tồn tại
    try {
      // (Không cần await, để nó chạy nền)
      _chatService.getOrCreateAiChatRoom();
    } catch (e) {
      print("ChatProvider: Error creating AI chat room: $e");
    }

    // Chạy đồng bộ chat với bạn bè ở nền
    _chatService.initializeChatsForFriends();
  }

  /// Hủy stream và xóa dữ liệu cache
  void _clearData() {
    print("ChatProvider: Clearing chat rooms stream and friends list...");
    _chatRoomsSubscription?.cancel();
    _chatRoomsSubscription = null;
    _chatRooms = [];
    _friendsList = [];
    _isLoading = false; // Reset loading flags
    _isLoadingFriends = false;
    notifyListeners(); // Thông báo cho UI biết dữ liệu đã trống
  }

  // --- CÁC HÀM HÀNH ĐỘNG---
  Future<String> startChatWithFriend(
      String friendId, {
        bool sendInitialMessage = false,
      }) async {
    return await _chatService.getOrCreateChatWithUser(
      friendId,
      sendInitialMessage: sendInitialMessage,
    );
  }

  Future<String> createGroupChat({
    required String groupName,
    required List<String> memberIds,
  }) async {
    return await _chatService.createGroupChatRoom(
      memberIds: memberIds,
      groupName: groupName,
    );
  }
}

