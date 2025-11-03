import 'dart:async';
import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/home/services/post_service.dart';
import 'package:wislite/features/profile/services/profile_service.dart';
import 'package:wislite/features/friends/services/friends_service.dart';

class UserDataProvider with ChangeNotifier {
  final PostService _postService = PostService();
  final ProfileService _profileService = ProfileService();
  final FriendsService _friendsService = FriendsService();
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // Cache
  final Map<String, UserModel> _userCache = {};
  final Map<String, List<Post>> _postsCache = {};
  final Map<String, int> _friendCountCache = {};
  // Subscriptions
  final Map<String, StreamSubscription> _postSubscriptions = {};
  StreamSubscription? _authSubscription;
  StreamSubscription? _currentUserSubscription;
  UserModel? _currentUserModel;

  // Getters
  UserModel? get currentUserModel => _currentUserModel;
  UserModel? getUser(String userId) {
    if (userId == _currentUserModel?.uid) {
      return _currentUserModel;
    }
    return _userCache[userId];
  }
  List<Post>? getPosts(String userId) => _postsCache[userId];
  int? getFriendCount(String userId) => _friendCountCache[userId];

  final Map<String, bool> _isLoadingUser = {};
  bool isLoadingUser(String userId) => _isLoadingUser[userId] ?? false;
  // --------------------------------------------------------

  UserDataProvider() {
    print("UserDataProvider initialized. Listening to auth changes...");
    _listenToAuthChanges();
    if (_auth.currentUser != null) {
      _startCurrentUserListener(_auth.currentUser!.uid);
      fetchPostsIfNeeded(_auth.currentUser!.uid);
      // Gọi fetch 1 lần cho friend count
      fetchUserIfNeeded(_auth.currentUser!.uid);
      // ---------------------------------------
    }
  }

  @override
  void dispose() {
    print("Disposing UserDataProvider...");
    _authSubscription?.cancel();
    _clearAllData();
    super.dispose();
  }

  // --- AUTH & DATA CLEANUP ---
  void _listenToAuthChanges() {
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        print("UserDataProvider: User signed in (${user.uid}).");
        _startCurrentUserListener(user.uid);
        fetchPostsIfNeeded(user.uid);
        // Gọi fetch 1 lần cho friend count
        fetchUserIfNeeded(user.uid);
        // ---------------------------------------
      } else {
        print("UserDataProvider: User signed out. Clearing data...");
        _clearAllData();
      }
    });
  }

  /// Chỉ lắng nghe real-time doc của user hiện tại]
  void _startCurrentUserListener(String userId) {
    _currentUserSubscription?.cancel();

    print("UserDataProvider: Starting REALTIME listener for user $userId");

    _currentUserSubscription = _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists) {
        _currentUserModel = UserModel.fromFirestore(snapshot);
        _userCache[userId] = _currentUserModel!;
        print("UserDataProvider: Current user data UPDATED (Status: ${_currentUserModel?.status.name})");
        notifyListeners(); // Thông báo (VD: cho MainLayout để kiểm tra banned)
      } else {
        print("UserDataProvider: Current user document deleted!");
        _clearAllData();
      }
    }, onError: (error) {
      print("UserDataProvider: Error listening to current user: $error");
    });

    // ---------------------------------------------
  }

  void _clearAllData() {
    print("UserDataProvider: Clearing cache and listeners.");
    _currentUserSubscription?.cancel();
    _currentUserSubscription = null;
    _currentUserModel = null;

    _postSubscriptions.values.forEach((sub) => sub.cancel());
    _postSubscriptions.clear();
    _userCache.clear();
    _postsCache.clear();
    _friendCountCache.clear();
    _isLoadingUser.clear();
    if (hasListeners) notifyListeners();
  }

  // --- DATA FETCHING ---
  /// Tải 1 lần (cho friend count) hoặc tải user khác
  Future<void> fetchUserIfNeeded(String userId) async {
    if (userId.isEmpty) {
      print("Cảnh báo (fetchUserIfNeeded): userId rỗng!");
      return;
    }

    bool shouldFetchFriendCount = false;
    // Chỉ đếm bạn bè NẾU là profile của user hiện tại VÀ chưa có trong cache
    if (userId == _auth.currentUser?.uid && !_friendCountCache.containsKey(userId)) {
      shouldFetchFriendCount = true;
    }

    // Không tải lại nếu đã có user và (không cần tải count HOẶC count đã có)
    if (_userCache.containsKey(userId) && !shouldFetchFriendCount) {
      return;
    }
    // Không tải lại nếu đang tải
    if (_isLoadingUser[userId] == true) return;


    _isLoadingUser[userId] = true;
    // Thông báo cho PostCard biết là đang tải
    if (userId != _auth.currentUser?.uid) {
      notifyListeners();
    }

    try {
      print("Fetching user details (Count, etc) for: $userId");
      final List<Future<dynamic>> tasks = [];

      // Chỉ tải user doc nếu listener chưa tải (cho user khác)
      if (!_userCache.containsKey(userId)) {
        tasks.add(_postService.getUserDetails(userId)); // Task 0: Tải user
      }
      if (shouldFetchFriendCount) {
        tasks.add(_friendsService.getFriendsCount(userId)); // Task 1: Tải count
      }

      if (tasks.isEmpty) {
        _isLoadingUser[userId] = false;
        // Không cần notify nếu không làm gì
        return;
      }

      final results = await Future.wait(tasks);
      int resultIndex = 0;

      if (!_userCache.containsKey(userId)) {
        final userDoc = results[resultIndex++] as DocumentSnapshot;
        if (userDoc.exists) {
          _userCache[userId] = UserModel.fromFirestore(userDoc);
        } else {
          print("Cảnh báo: Không tìm thấy user với ID: $userId");
        }
      }
      if (shouldFetchFriendCount) {
        _friendCountCache[userId] = results[resultIndex] as int;
      }

    } catch (e) {
      print("Lỗi fetchUserIfNeeded cho user $userId: $e");
      if (shouldFetchFriendCount) _friendCountCache[userId] = 0;
    } finally {
      if (hasListeners) {
        _isLoadingUser[userId] = false;
        notifyListeners(); // Thông báo khi tất cả đã xong
      }
    }
  }

  void fetchPostsIfNeeded(String userId) {
    if (userId.isEmpty) return;
    if (_postSubscriptions.containsKey(userId)) return;
    print("Starting to listen for posts from user: $userId");
    try {
      final subscription = _profileService.getUserPosts(userId).listen(
              (posts) {
            if (!hasListeners) return;
            _postsCache[userId] = posts;
            notifyListeners();
          },
          onError: (error) {
            print("Lỗi lắng nghe bài đăng của user $userId: $error");
            _postsCache.remove(userId);
            _postSubscriptions[userId]?.cancel();
            _postSubscriptions.remove(userId);
            if (hasListeners) notifyListeners();
          }
      );
      _postSubscriptions[userId] = subscription;
    } catch (e) {
      print("Lỗi khi bắt đầu lắng nghe fetchPostsIfNeeded cho user $userId: $e");
    }
  }
  Future<void> refreshProfileData(String userId) async {
    if (userId.isEmpty) return;
    _userCache.remove(userId);
    _friendCountCache.remove(userId);
    _postsCache.remove(userId);
    _postSubscriptions[userId]?.cancel();
    _postSubscriptions.remove(userId);
    fetchPostsIfNeeded(userId);
    await fetchUserIfNeeded(userId);
  }
  Future<void> updateProfile(String userId, {
    String? username,
    String? description,
    File? avatarFile,
    String? locationName,
    GeoPoint? locationGeoPoint,
  }) async {
    if (userId.isEmpty) throw Exception('User ID không hợp lệ.');
    try {
      String? newAvatarUrl;
      if (avatarFile != null) {
        newAvatarUrl = await _profileService.updateAvatar(userId, avatarFile);
      }
      Map<String, dynamic> dataToUpdate = {};
      if (username != null) dataToUpdate['username'] = username;
      if (description != null) dataToUpdate['description'] = description;
      if (newAvatarUrl != null) dataToUpdate['avatarUrl'] = newAvatarUrl;
      dataToUpdate['locationName'] = locationName;
      dataToUpdate['locationGeoPoint'] = locationGeoPoint;
      if (dataToUpdate.isNotEmpty) {
        await _profileService.updateUserProfile(userId, dataToUpdate);
      }
    } catch (e) {
      print("Lỗi updateProfile (provider) cho user $userId: $e");
      throw Exception('Cập nhật thông tin thất bại.');
    }
  }
}