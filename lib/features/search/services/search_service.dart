import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/common/utils/hashtag_utils.dart';

class SearchService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  /// Tìm kiếm người dùng theo email (chính xác)
  Future<List<UserModel>> searchUsersByEmail(String emailQuery) async {
    if (emailQuery.isEmpty) return [];

    try {
      final snapshot = await _firestore
          .collection('users')
          .where('email', isEqualTo: emailQuery.trim().toLowerCase()) // Tìm kiếm chính xác email
          .limit(10) // Giới hạn kết quả
          .get();

      return snapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    } catch (e) {
      print("Lỗi searchUsersByEmail: $e");
      return [];
    }
  }

  /// Tìm kiếm bài đăng theo hashtag (chính xác)
  Future<List<Post>> searchPostsByHashtag(String hashtagQuery) async {
    if (hashtagQuery.isEmpty) return [];

    // 1. Chuẩn hóa hashtag tìm kiếm
    String formattedHashtag = HashtagUtils.formatSearchHashtag(hashtagQuery);

    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('hashtag', arrayContains: formattedHashtag)
          .where('status', isEqualTo: 'public')
          .orderBy('createdAt', descending: true)
          .limit(20)
          .get();

      return snapshot.docs.map((doc) => Post.fromFirestore(doc)).toList();
    } catch (e) {
      print("Lỗi searchPostsByHashtag: $e");
      // 3. Cập nhật gợi ý index nếu cần
      if (e.toString().contains("index")) {
        print("Gợi ý: Bạn cần tạo composite index cho 'hashtags' (ARRAY) và 'createdAt' (DESC) trong collection 'posts'.");
      }
      return [];
    }
  }


  Future<List<Post>> searchPostsByContent(String contentQuery) async {
    if (contentQuery.isEmpty) return [];

    try {
      final snapshot = await _firestore
          .collection('posts')
          .where('content', isGreaterThanOrEqualTo: contentQuery.trim())
          .where('content', isLessThanOrEqualTo: '${contentQuery.trim()}\uf8ff') // Ký tự đặc biệt để giới hạn phạm vi
          .where('status', isEqualTo: 'public')
          .orderBy('content') // Bắt buộc orderBy trường đang lọc
          .orderBy('createdAt', descending: true) // Sắp xếp phụ
          .limit(20)
          .get();

      // Cần lọc lại ở client vì isGreaterThanOrEqualTo không chính xác
      final results = snapshot.docs
          .map((doc) => Post.fromFirestore(doc))
          .where((post) => post.content.toLowerCase().contains(contentQuery.trim().toLowerCase()))
          .toList();

      return results;
    } catch (e) {
      print("Lỗi searchPostsByContent: $e");
      if (e.toString().contains("index")) {
        print("Gợi ý: Bạn cần tạo composite index cho 'content' (ASC) và 'createdAt' (DESC) trong collection 'posts'.");
      }
      return [];
    }
  }
}