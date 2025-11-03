import 'dart:io';
import 'package:flutter/material.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/home/services/post_service.dart';
import 'package:wislite/features/profile/services/profile_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileProvider with ChangeNotifier {
  final ProfileService _profileService = ProfileService();
  final PostService _postService = PostService();

  UserModel? _user;
  List<Post> _posts = [];
  bool _isLoading = false;

  UserModel? get user => _user;
  List<Post> get posts => _posts;
  bool get isLoading => _isLoading;

  // Lấy toàn bộ dữ liệu cho một trang profile
  Future<void> fetchProfileData(String userId) async {
    _isLoading = true;
    notifyListeners();

    try {
      // Lấy thông tin user
      final userDoc = await _postService.getUserDetails(userId);
      if (userDoc.exists) {
        _user = UserModel.fromFirestore(userDoc);
      }

      // Lấy danh sách bài đăng của user
      _profileService.getUserPosts(userId).listen((posts) {
        _posts = posts;
        notifyListeners();
      });

    } catch (e) {
      print("Lỗi fetchProfileData: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  // Cập nhật thông tin
  Future<void> updateProfile(String userId, {
    String? username,
    String? description,
    File? avatarFile,
    String? locationName,
    GeoPoint? locationGeoPoint,
  }) async {
    _isLoading = true;
    notifyListeners();

    try {
      // Cập nhật avatar nếu có
      if (avatarFile != null) {
        await _profileService.updateAvatar(userId, avatarFile);
      }

      // Cập nhật các trường text và vị trí
      Map<String, dynamic> dataToUpdate = {};
      if (username != null) dataToUpdate['username'] = username;
      if (description != null) dataToUpdate['description'] = description;
      dataToUpdate['locationName'] = locationName;
      dataToUpdate['locationGeoPoint'] = locationGeoPoint;

      if (dataToUpdate.isNotEmpty) {
        await _profileService.updateUserProfile(userId, dataToUpdate);
      }

      // Tải lại dữ liệu sau khi cập nhật
      await fetchProfileData(userId);

    } catch (e) {
      print("Lỗi updateProfile (providers): $e");
      throw Exception('Cập nhật thất bại.');
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}