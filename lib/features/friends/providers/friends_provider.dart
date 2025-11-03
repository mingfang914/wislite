import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/friends/services/friends_service.dart';

class FriendsProvider with ChangeNotifier {
  final FriendsService _friendsService = FriendsService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // State
  bool _isLoading = false; // Loading chỉ dùng cho 'suggestedUsers'
  List<UserModel> _suggestedUsers = [];
  List<UserModel> _friendRequests = [];
  List<UserModel> _sentRequests = [];
  List<UserModel> _friendsList = [];

  // Getters
  bool get isLoading => _isLoading;
  List<UserModel> get suggestedUsers => _suggestedUsers;
  List<UserModel> get friendRequests => _friendRequests;
  List<UserModel> get sentRequests => _sentRequests;
  List<UserModel> get friendsList => _friendsList;

  // Listener cho Auth State
  StreamSubscription? _authSubscription;

  StreamSubscription? _requestsSub;
  StreamSubscription? _sentSub;
  StreamSubscription? _friendsSub;

  FriendsProvider() {
    print("FriendsProvider initialized. Listening to auth changes...");
    _listenToAuthChanges();
    if (_auth.currentUser != null) {
      _loadStaticData();
      _startListeners(_auth.currentUser!.uid); // Bắt đầu lắng nghe (real-time)
    }
  }

  @override
  void dispose() {
    print("Disposing FriendsProvider...");
    _authSubscription?.cancel();
    _clearData();
    super.dispose();
  }

  /// Lắng nghe thay đổi trạng thái đăng nhập
  void _listenToAuthChanges() {
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        print("FriendsProvider: User detected (${user.uid}). Loading...");
        _loadStaticData(); // Tải Gợi ý (1 lần)
        _startListeners(user.uid); // Bắt đầu lắng nghe (real-time)
      } else {
        print("FriendsProvider: User signed out. Clearing data...");
        _clearData(); // Xóa dữ liệu cũ
      }
    });
  }

  ///Tải dữ liệu tĩnh (chỉ Gợi ý) 1 lần
  Future<void> _loadStaticData() async {
    if (_auth.currentUser == null) return;
    _isLoading = true;
    notifyListeners();
    try {
      _suggestedUsers = await _friendsService.getSuggestedUsers();
      print("FriendsProvider: Suggested data loaded.");
    } catch (e) {
      print("FriendsProvider: Error loading suggested data: $e");
      _suggestedUsers = [];
    } finally {
      if (hasListeners) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  /// Bắt đầu lắng nghe các stream real-time
  void _startListeners(String userId) {
    // Hủy các listener cũ trước khi tạo mới
    _requestsSub?.cancel();
    _sentSub?.cancel();
    _friendsSub?.cancel();

    print("FriendsProvider: Starting REALTIME listeners for user $userId");

    // Lắng nghe Lời mời nhận được
    _requestsSub = _friendsService.getFriendRequestsStream().listen((users) {
      _friendRequests = users;
      if (hasListeners) notifyListeners();
    }, onError: (e) => print("Lỗi stream lời mời nhận: $e"));

    // Lắng nghe Lời mời đã gửi
    _sentSub = _friendsService.getSentRequestsStream().listen((users) {
      _sentRequests = users;
      if (hasListeners) notifyListeners();
    }, onError: (e) => print("Lỗi stream lời mời gửi: $e"));

    // Lắng nghe Danh sách bạn bè
    _friendsSub = _friendsService.getFriendsListStream().listen((users) {
      _friendsList = users;
      if (hasListeners) notifyListeners();
    }, onError: (e) => print("Lỗi stream bạn bè: $e"));
  }

  /// Tải lại dữ liệu (chỉ tải lại gợi ý)
  Future<void> loadInitialData() async {
    // Hàm này giờ chỉ tải lại phần Gợi ý
    await _loadStaticData();
    // Các stream kia vẫn đang chạy, không cần làm gì thêm
  }

  /// Xóa dữ liệu (thêm hủy listener)
  void _clearData() {
    _requestsSub?.cancel();
    _sentSub?.cancel();
    _friendsSub?.cancel();
    _suggestedUsers = [];
    _friendRequests = [];
    _sentRequests = [];
    _friendsList = [];
    _isLoading = false;
    if (hasListeners) notifyListeners();
  }


  // --- CÁC HÀM HÀNH ĐỘNG VỚI "OPTIMISTIC UPDATES" ---
  Future<void> sendRequest(UserModel user) async {
    final originalSuggestIndex = _suggestedUsers.indexWhere((u) => u.uid == user.uid);
    bool removedFromSuggest = false;
    if (originalSuggestIndex != -1) {
      _suggestedUsers.removeAt(originalSuggestIndex);
      removedFromSuggest = true;
    }
    bool addedToSent = false;
    if (!_sentRequests.any((u) => u.uid == user.uid)) {
      _sentRequests.insert(0, user);
      addedToSent = true;
    }
    if (removedFromSuggest || addedToSent) notifyListeners(); // Cập nhật UI ngay

    try {
      await _friendsService.sendFriendRequest(user.uid);
    } catch (e) {
      print("Lỗi sendRequest: $e");
      // Hoàn tác UI nếu lỗi
      if (addedToSent) _sentRequests.removeWhere((u) => u.uid == user.uid);
      if (removedFromSuggest) _suggestedUsers.insert(originalSuggestIndex, user);
      if (hasListeners) notifyListeners();
    }
  }

  Future<void> cancelRequest(UserModel user) async {
    final bool wasInSent = _sentRequests.any((u) => u.uid == user.uid);
    int originalSuggestIndex = -1;
    if (wasInSent) {
      _sentRequests.removeWhere((u) => u.uid == user.uid);
    }
    if (!_suggestedUsers.any((u) => u.uid == user.uid)) {
      _suggestedUsers.insert(0, user);
      originalSuggestIndex = 0;
    }
    if (wasInSent || originalSuggestIndex != -1) notifyListeners();

    try {
      await _friendsService.cancelFriendRequest(user.uid);
    } catch (e) {
      print("Lỗi cancelRequest: $e");
      // Hoàn tác UI
      if (originalSuggestIndex != -1) _suggestedUsers.removeWhere((u) => u.uid == user.uid);
      if (wasInSent && !_sentRequests.any((u) => u.uid == user.uid)) {
        _sentRequests.insert(0, user);
      }
      if (hasListeners) notifyListeners();
    }
  }


  Future<void> acceptRequest(UserModel user) async {
    final bool wasInRequests = _friendRequests.any((u) => u.uid == user.uid);
    bool addedToFriends = false;
    if(wasInRequests){
      _friendRequests.removeWhere((u) => u.uid == user.uid);
    }
    if (!_friendsList.any((u) => u.uid == user.uid)) {
      _friendsList.insert(0, user);
      addedToFriends = true;
    }
    if(wasInRequests || addedToFriends) notifyListeners();

    try {
      await _friendsService.acceptFriendRequest(user.uid);
    } catch (e) {
      print("Lỗi acceptRequest: $e");
      // Hoàn tác UI
      if (addedToFriends) _friendsList.removeWhere((u) => u.uid == user.uid);
      if (wasInRequests && !_friendRequests.any((u) => u.uid == user.uid)) {
        _friendRequests.insert(0, user);
      }
      if (hasListeners) notifyListeners();
    }
  }

  Future<void> removeFriend(UserModel user) async {
    final bool wasInFriends = _friendsList.any((u) => u.uid == user.uid);
    int originalSuggestIndex = -1;
    if(wasInFriends){
      _friendsList.removeWhere((u) => u.uid == user.uid);
    }
    if (!_suggestedUsers.any((u) => u.uid == user.uid)) {
      _suggestedUsers.insert(0, user);
      originalSuggestIndex = 0;
    }
    if(wasInFriends || originalSuggestIndex != -1) notifyListeners();

    try {
      await _friendsService.removeFriend(user.uid);
    } catch (e) {
      print("Lỗi removeFriend: $e");
      // Hoàn tác UI
      if (originalSuggestIndex != -1) _suggestedUsers.removeWhere((u) => u.uid == user.uid);
      if (wasInFriends && !_friendsList.any((u) => u.uid == user.uid)) {
        _friendsList.insert(0, user);
      }
      if (hasListeners) notifyListeners();
    }
  }
}

