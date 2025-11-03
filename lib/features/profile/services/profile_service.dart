import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
// Sử dụng đường dẫn của bạn
import 'package:wislite/common/models/post_model.dart';

class ProfileService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final CloudinaryPublic _cloudinary = CloudinaryPublic(
    dotenv.env['CLOUDINARY_CLOUD_NAME']!,
    dotenv.env['CLOUDINARY_UPLOAD_PRESET']!,
    cache: false,
  );

  // Lấy danh sách bài đăng của một user cụ thể
  Stream<List<Post>> getUserPosts(String userId) {
    return _firestore
        .collection('posts')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((snapshot) =>
        snapshot.docs.map((doc) => Post.fromFirestore(doc)).toList());
  }

  // Cập nhật thông tin profile (username,description, location)
  Future<void> updateUserProfile(String userId, Map<String, dynamic> data) async {
    try {
      await _firestore.collection('users').doc(userId).update(data);
    } catch (e) {
      print("Lỗi khi cập nhật profile: $e");
      throw Exception('Cập nhật thông tin thất bại.');
    }
  }

  // Cập nhật avatar
  Future<String> updateAvatar(String userId, File imageFile) async {
    try {
      final String? uploadPreset = dotenv.env['CLOUDINARY_UPLOAD_PRESET'];
      if (uploadPreset == null || uploadPreset.isEmpty) {
        throw Exception("Chưa cấu hình CLOUDINARY_UPLOAD_PRESET");
      }

      final response = await _cloudinary.uploadFile(
        CloudinaryFile.fromFile(imageFile.path,
            folder: 'avatars/$userId',
            resourceType: CloudinaryResourceType.Image),
        uploadPreset: uploadPreset,
      );

      final newAvatarUrl = response.secureUrl;

      // Cập nhật URL mới vào Firestore
      await _firestore.collection('users').doc(userId).update({
        'avatarUrl': newAvatarUrl,
      });

      return newAvatarUrl;
    } catch (e) {
      print("Lỗi khi cập nhật avatar: $e");
      throw Exception('Cập nhật ảnh đại diện thất bại.');
    }
  }
}
