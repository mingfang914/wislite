import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/common/models/comment_model.dart';
import 'package:wislite/features/comment/services/comment_service.dart';

class CommentProvider with ChangeNotifier {
  final CommentService _commentService = CommentService();
  final String _postId; // ID của bài đăng đang xem bình luận
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;

  // --- State Quản lý Dữ liệu Bình luận ---
  List<CommentModel> _comments = []; // Danh sách bình luận phẳng
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMoreComments = true;
  DocumentSnapshot? _lastDocument; // Document cuối cùng để phân trang
  String? _error;
  StreamSubscription? _commentStreamSubscription; // Để hủy stream

  // --- State Quản lý Tương tác ---
  String? _replyingToCommentId; // ID của bình luận đang được phản hồi
  String? _replyingToUsername;  // Tên người đang được phản hồi
  Map<String, bool> _commentLikeStatus = {}; // Cache trạng thái like của user hiện tại

  // --- Getters ---
  List<CommentModel> get comments => _comments;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreComments => _hasMoreComments;
  String? get error => _error;
  String? get replyingToCommentId => _replyingToCommentId;
  String? get replyingToUsername => _replyingToUsername;
  Map<String, bool> get commentLikeStatus => _commentLikeStatus;

  CommentProvider(this._postId) {
    print("CommentProvider initialized for post: $_postId");
    loadInitialComments();
  }

  @override
  void dispose() {
    print("Disposing CommentProvider for post: $_postId");
    _commentStreamSubscription?.cancel(); // Hủy stream khi provider bị hủy
    super.dispose();
  }

  /// Tải trang bình luận đầu tiên
  Future<void> loadInitialComments() async {
    if (_isLoading) return; // Tránh gọi lại khi đang tải

    _isLoading = true;
    _hasMoreComments = true; // Reset trạng thái phân trang
    _lastDocument = null;
    _error = null;
    notifyListeners();

    try {
      // Hủy stream cũ nếu có
      await _commentStreamSubscription?.cancel();

      // Bắt đầu lắng nghe stream mới
      _commentStreamSubscription = _commentService
          .getCommentsStream(_postId, limit: 15) // Tải 15 comment đầu
          .listen(
            (fetchedComments) {
          print("Received ${fetchedComments.length} initial comments for post: $_postId");
          _comments = fetchedComments;
          if (fetchedComments.isNotEmpty) {
          }
          _hasMoreComments = fetchedComments.length >= 15;
          _isLoading = false;
          _error = null;
          _checkInitialLikeStatus(fetchedComments);
          notifyListeners();
        },
        onError: (err) {
          print("Error loading initial comments for post $_postId: $err");
          _isLoading = false;
          _error = "Không thể tải bình luận.";
          _comments = [];
          notifyListeners();
        },
      );
    } catch (e) {
      print("Error setting up initial comment stream for post $_postId: $e");
      _isLoading = false;
      _error = "Đã xảy ra lỗi.";
      if(hasListeners) notifyListeners();
    }
  }

  Future<void> updateComment(String commentId, String newContent) async {
    final originalCommentIndex = _comments.indexWhere((c) => c.commentId == commentId);
    if (originalCommentIndex == -1) return; // Không tìm thấy

    final originalComment = _comments[originalCommentIndex];
    // Tạo comment mới với nội dung và editedAt đã cập nhật
    final updatedComment = CommentModel(
      commentId: originalComment.commentId,
      postId: originalComment.postId,
      userId: originalComment.userId,
      username: originalComment.username,
      avatarUrl: originalComment.avatarUrl,
      content: newContent, // <-- Nội dung mới
      imageUrl: originalComment.imageUrl,
      createdAt: originalComment.createdAt,
      parentId: originalComment.parentId,
      level: originalComment.level,
      likeCount: originalComment.likeCount,
      isDeleted: originalComment.isDeleted,
      editedAt: Timestamp.now(),
    );

    _comments[originalCommentIndex] = updatedComment;
    notifyListeners();

    try {
      await _commentService.editComment(
        postId: _postId,
        commentId: commentId,
        newContent: newContent,
      );
      print("Comment updated successfully in provider: $commentId");
    } catch (e) {
      print("Error updating comment $commentId in provider: $e");
      // --- Rollback ---
      _comments[originalCommentIndex] = originalComment; // Khôi phục comment cũ
      notifyListeners();
      // Hiển thị lỗi
      _error = "Không thể sửa bình luận.";
      notifyListeners();
    }
  }

  /// Tải thêm bình luận (phân trang)
  Future<void> loadMoreComments() async {
    if (_isLoadingMore || !_hasMoreComments || _comments.isEmpty) return;

    _isLoadingMore = true;
    notifyListeners();

    try {
      final lastCommentId = _comments.last.commentId;
      final lastSnapshot = await FirebaseFirestore.instance
          .collection('posts').doc(_postId)
          .collection('comments').doc(lastCommentId)
          .get();

      if (!lastSnapshot.exists) {
        _hasMoreComments = false;
        _isLoadingMore = false;
        notifyListeners();
        return;
      }
      _lastDocument = lastSnapshot;


      final nextPageComments = await _commentService
          .getCommentsStream(_postId, limit: 15, startAfterDoc: _lastDocument)
          .first; // Lấy dữ liệu 1 lần

      print("Loaded ${nextPageComments.length} more comments for post: $_postId");

      _comments.addAll(nextPageComments); // Thêm vào danh sách hiện tại
      _hasMoreComments = nextPageComments.length >= 15;
      _isLoadingMore = false;
      _error = null;
      _checkInitialLikeStatus(nextPageComments); // Kiểm tra like cho comment mới
      notifyListeners();

    } catch (e) {
      print("Error loading more comments for post $_postId: $e");
      _isLoadingMore = false;
      _error = "Không thể tải thêm bình luận.";
      if (hasListeners) notifyListeners();
    }
  }

  /// Đăng một bình luận mới (gốc hoặc phản hồi)
  Future<void> postComment(String content) async {
    if (content.trim().isEmpty) return;

    final parentId = _replyingToCommentId;
    // Xác định level dựa trên comment cha (nếu có)
    int level = 0;
    if (parentId != null) {
      final parentComment = _comments.firstWhere((c) => c.commentId == parentId, orElse: () => throw Exception('Parent comment not found'));
      level = parentComment.level + 1;
    }

    // Tạo comment tạm thời để hiển thị ngay lập tức
    final tempId = 'temp_${DateTime.now().millisecondsSinceEpoch}'; // ID tạm
    final currentUser = FirebaseAuth.instance.currentUser!; // Chắc chắn đã đăng nhập
    final tempComment = CommentModel(
      commentId: tempId,
      postId: _postId,
      userId: currentUser.uid,
      username: currentUser.displayName ?? 'Bạn', // Lấy tên tạm
      avatarUrl: currentUser.photoURL, // Lấy avatar tạm
      content: content.trim(),
      createdAt: Timestamp.now(),
      parentId: parentId,
      level: level,
      likeCount: 0,
    );
    // Thêm vào đầu danh sách (hoặc vị trí phù hợp nếu là reply)
    _comments.insert(0, tempComment);
    // Xóa trạng thái đang phản hồi
    _replyingToCommentId = null;
    _replyingToUsername = null;
    notifyListeners();

    try {
      // Gọi service để lưu vào Firestore
      await _commentService.addComment(
        postId: _postId,
        content: content.trim(),
        parentId: parentId,
        level: level,
      );
      print("Comment posted successfully for post: $_postId");

    } catch (e) {
      print("Error posting comment for post $_postId: $e");
      _comments.removeWhere((c) => c.commentId == tempId); // Xóa comment tạm
      notifyListeners();
      // Hiển thị lỗi cho người dùng
      _error = "Không thể gửi bình luận."; // Cần cơ chế hiển thị lỗi tốt hơn
      notifyListeners();
    }
  }

  /// Xóa một bình luận
  Future<void> deleteComment(String commentId) async {
    final originalCommentIndex = _comments.indexWhere((c) => c.commentId == commentId);
    if (originalCommentIndex == -1) return;
    final originalComment = _comments[originalCommentIndex];
    _comments.removeAt(originalCommentIndex);
    notifyListeners();

    try {
      await _commentService.deleteComment(postId: _postId, commentId: commentId);
      print("Comment deleted successfully: $commentId");
    } catch (e) {
      print("Error deleting comment $commentId: $e");
      _comments.insert(originalCommentIndex, originalComment);
      notifyListeners();
      _error = "Không thể xóa bình luận.";
      notifyListeners();
    }
  }


  /// Thích/Bỏ thích một bình luận
  Future<void> toggleCommentLike(String commentId) async {
    final isCurrentlyLiked = _commentLikeStatus[commentId] ?? false; // Lấy trạng thái hiện tại từ cache
    final originalCommentIndex = _comments.indexWhere((c) => c.commentId == commentId);
    if (originalCommentIndex == -1) return; // Không tìm thấy

    _commentLikeStatus[commentId] = !isCurrentlyLiked; // Cập nhật cache trạng thái like
    // Cập nhật likeCount trên model trong danh sách _comments
    final currentComment = _comments[originalCommentIndex];
    final updatedComment = CommentModel(
        commentId: currentComment.commentId,
        postId: currentComment.postId,
        userId: currentComment.userId,
        username: currentComment.username,
        avatarUrl: currentComment.avatarUrl,
        content: currentComment.content,
        imageUrl: currentComment.imageUrl,
        createdAt: currentComment.createdAt,
        parentId: currentComment.parentId,
        level: currentComment.level,
        likeCount: isCurrentlyLiked ? currentComment.likeCount - 1 : currentComment.likeCount + 1 // Cập nhật count
    );
    _comments[originalCommentIndex] = updatedComment;
    notifyListeners();

    try {
      await _commentService.toggleCommentLike(
        postId: _postId,
        commentId: commentId,
        isCurrentlyLiked: isCurrentlyLiked,
      );
      print("Comment like toggled for: $commentId");
    } catch (e) {
      print("Error toggling comment like for $commentId: $e");
      _commentLikeStatus[commentId] = isCurrentlyLiked; // Khôi phục cache like
      _comments[originalCommentIndex] = currentComment; // Khôi phục model cũ
      notifyListeners();
      _error = "Không thể thích/bỏ thích.";
      notifyListeners();
    }
  }

  /// Đặt trạng thái đang phản hồi bình luận nào
  void setReplyingTo(CommentModel? comment) {
    if (comment == null) {
      _replyingToCommentId = null;
      _replyingToUsername = null;
    } else {
      _replyingToCommentId = comment.commentId;
      _replyingToUsername = comment.username;
    }
    notifyListeners();
  }

  /// Kiểm tra trạng thái like ban đầu cho danh sách bình luận
  Future<void> _checkInitialLikeStatus(List<CommentModel> commentsToCheck) async {
    if (commentsToCheck.isEmpty) return;
    // Tải song song trạng thái like cho các comment mới
    final likeChecks = commentsToCheck.map((comment) async {
      // Chỉ kiểm tra nếu chưa có trong cache
      if (!_commentLikeStatus.containsKey(comment.commentId)) {
        final liked = await _commentService.checkIfUserLikedComment(_postId, comment.commentId);
        // Kiểm tra mounted trước khi cập nhật state
        if (hasListeners) {
          _commentLikeStatus[comment.commentId] = liked;
        }
      }
    }).toList();

    await Future.wait(likeChecks);
    if (hasListeners) {

      notifyListeners();
    }

  }

}
