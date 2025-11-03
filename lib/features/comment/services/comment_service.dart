import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/comment_model.dart';

class CommentService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  /// Lấy stream danh sách bình luận (gốc và phản hồi) cho một bài đăng, hỗ trợ phân trang.
  Stream<List<CommentModel>> getCommentsStream(
      String postId, {
        int limit = 20, // Số lượng bình luận tải mỗi lần
        DocumentSnapshot? startAfterDoc, // Document cuối cùng của trang trước
      }) {
    // Tham chiếu đến collection con 'comments' của bài đăng
    Query query = _firestore
        .collection('posts')
        .doc(postId)
        .collection('comments')
        .orderBy('createdAt', descending: false) // Sắp xếp cũ nhất trước để phân trang
        .limit(limit);

    // Nếu có startAfterDoc, bắt đầu truy vấn từ sau document đó
    if (startAfterDoc != null) {
      query = query.startAfterDocument(startAfterDoc);
    }

    return query.snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => CommentModel.fromFirestore(doc)).toList();
    });
  }

  /// Thêm một bình luận hoặc phản hồi mới.
  Future<void> addComment({
    required String postId,
    required String content,
    String? parentId, // Null nếu là bình luận gốc
    int level = 0,     // 0 nếu là gốc, 1 nếu là phản hồi cấp 1...
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) {
      throw Exception("Người dùng chưa đăng nhập!");
    }

    // Lấy thông tin user hiện tại để denormalize
    final String username = currentUser.displayName ?? 'Người dùng ẩn';
    final String? avatarUrl = currentUser.photoURL;

    final commentCollection = _firestore.collection('posts').doc(postId).collection('comments');
    final newCommentRef = commentCollection.doc(); // Tạo ID mới cho bình luận

    final newComment = CommentModel(
      commentId: newCommentRef.id,
      postId: postId,
      userId: currentUser.uid,
      username: username,
      avatarUrl: avatarUrl,
      content: content,
      createdAt: Timestamp.now(),
      parentId: parentId,
      level: parentId == null ? 0 : level, // Xác định level dựa trên parentId
      likeCount: 0,
    );

    // Tham chiếu đến document bài đăng cha
    final postDocRef = _firestore.collection('posts').doc(postId);

    await _firestore.runTransaction((transaction) async {

      transaction.set(newCommentRef, newComment.toFirestore());

      // 3. Cập nhật (update) commentCount trên bài đăng cha
      transaction.update(postDocRef, {
        'commentCount': FieldValue.increment(1),
      });
    });
    print("Comment added successfully for post $postId");
  }

  /// Xóa một bình luận (và cập nhật commentCount)
  Future<void> deleteComment({
    required String postId,
    required String commentId,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("User not logged in");

    // Tham chiếu đến comment cần xóa và post cha
    final commentRef = _firestore.collection('posts').doc(postId).collection('comments').doc(commentId);
    final postRef = _firestore.collection('posts').doc(postId);
    // Tham chiếu đến collection comments để kiểm tra replies
    final commentsCollectionRef = _firestore.collection('posts').doc(postId).collection('comments');

    await _firestore.runTransaction((transaction) async {
      // 1. Đọc comment cần xóa để kiểm tra quyền và lấy thông tin
      DocumentSnapshot commentSnapshot = await transaction.get(commentRef);
      if (!commentSnapshot.exists) {
        print("Warning: Comment $commentId not found during delete.");
        return; // Không làm gì nếu comment đã bị xóa
      }
      // Kiểm tra quyền (chỉ chủ comment được xóa)
      if (commentSnapshot.get('userId') != currentUser.uid) {
        throw Exception("Không có quyền xóa bình luận này!");
      }

      // 2. Kiểm tra xem có phản hồi con nào không
      QuerySnapshot replySnapshot = await commentsCollectionRef
          .where('parentId', isEqualTo: commentId)
          .limit(1)
          .get();

      final bool hasReplies = replySnapshot.docs.isNotEmpty;

      // 3. Quyết định hành động dựa trên việc có reply hay không
      if (hasReplies) {
        print("Comment $commentId has replies. Performing soft delete.");
        transaction.update(commentRef, {
          'content': '[Bình luận đã bị xóa]',
          'userId': '', // Ẩn danh
          'username': 'Đã xóa',
          'avatarUrl': null,
          'isDeleted': true,
          // KHÔNG giảm commentCount trên bài đăng
        });
      } else {
        print("Comment $commentId has no replies. Performing hard delete.");
        transaction.delete(commentRef); // Xóa hẳn comment
        // Giảm commentCount trên bài đăng
        transaction.update(postRef, {
          'commentCount': FieldValue.increment(-1),
        });
      }
    });
    print("Comment delete process completed for: $commentId");
  }

  Future<void> editComment({
    required String postId,
    required String commentId,
    required String newContent,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("User not logged in");

    final commentRef = _firestore.collection('posts').doc(postId).collection('comments').doc(commentId);

    try {
      await commentRef.update({
        'content': newContent,
        'editedAt': Timestamp.now(),
      });
      print("Comment edited successfully: $commentId");
    } catch (e) {
      print("Error editing comment $commentId: $e");
      // Ném lỗi để Provider xử lý rollback nếu cần
      throw Exception("Không thể sửa bình luận.");
    }
  }

  /// Thích hoặc Bỏ thích một bình luận
  Future<void> toggleCommentLike({
    required String postId,
    required String commentId,
    required bool isCurrentlyLiked,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("User not logged in");
    final currentUserId = currentUser.uid;

    final commentDocRef = _firestore.collection('posts').doc(postId).collection('comments').doc(commentId);
    // Tham chiếu đến document like của user hiện tại trong subcollection 'likes' của comment
    final likeDocRef = commentDocRef.collection('likes').doc(currentUserId);

    await _firestore.runTransaction((transaction) async {

      if (isCurrentlyLiked) {
        // Bỏ thích: Xóa document like và giảm likeCount
        transaction.delete(likeDocRef);
        transaction.update(commentDocRef, {'likeCount': FieldValue.increment(-1)});
      } else {
        // Thích: Tạo document like và tăng likeCount
        transaction.set(likeDocRef, {'likedAt': Timestamp.now()});
        transaction.update(commentDocRef, {'likeCount': FieldValue.increment(1)});
      }
    });
    print("Comment like toggled successfully for comment: $commentId");
  }

  /// Kiểm tra xem user hiện tại đã thích comment này chưa (để hiển thị nút)
  // Có thể trả về Stream để cập nhật real-time
  Future<bool> checkIfUserLikedComment(String postId, String commentId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return false;
    try {
      final doc = await _firestore
          .collection('posts').doc(postId)
          .collection('comments').doc(commentId)
          .collection('likes').doc(currentUser.uid)
          .get();
      return doc.exists;
    } catch (e) {
      print("Lỗi checkIfUserLikedComment: $e");
      return false;
    }
  }

}
