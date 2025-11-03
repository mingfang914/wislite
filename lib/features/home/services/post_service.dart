import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloudinary_public/cloudinary_public.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:wislite/common/models/report_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/utils/hashtag_utils.dart';

class PostService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final CollectionReference _postsCollection;

  late final CloudinaryPublic _cloudinaryPublic;
  late final String? _cloudinaryUploadPreset;

  final List<String> supportedReactions = ['like', 'love', 'haha', 'wow', 'sad', 'angry'];

  PostService() : _postsCollection = FirebaseFirestore.instance.collection('posts') {
    final cloudName = dotenv.env['CLOUDINARY_CLOUD_NAME'];
    _cloudinaryUploadPreset = dotenv.env['CLOUDINARY_UPLOAD_PRESET'];

    if (cloudName == null || _cloudinaryUploadPreset == null) {
      print("LỖI: Thiếu biến môi trường Cloudinary (NAME hoặc PRESET) trong .env!");
      throw Exception("Cloudinary environment variables (NAME or PRESET) not set!");
    }
    _cloudinaryPublic = CloudinaryPublic(cloudName, _cloudinaryUploadPreset!, cache: false);
    print("Cloudinary Public Initialized for Upload.");
  }

  Stream<List<Post>> getPosts() {
    return _postsCollection
        .where('status', isEqualTo: 'public')
        .orderBy('createdAt', descending: true)
        .limit(50)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => Post.fromFirestore(doc)).toList());
  }

  Future<void> addPost({
    required String content,
    File? imageFile,
    String? hashtagInput,
    GeoPoint? location,
    String? status,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Người dùng chưa đăng nhập!");
    String? imageUrl;
    if (imageFile != null) {
      if (_cloudinaryUploadPreset == null || _cloudinaryUploadPreset!.isEmpty) {
        throw Exception("Chưa cấu hình CLOUDINARY_UPLOAD_PRESET");
      }
      try {
        CloudinaryResponse response = await _cloudinaryPublic.uploadFile(
          CloudinaryFile.fromFile(imageFile.path, folder: 'post_images/${currentUser.uid}', resourceType: CloudinaryResourceType.Image),
          uploadPreset: _cloudinaryUploadPreset,
        );
        imageUrl = response.secureUrl;
        print("Image uploaded: $imageUrl");
      } catch (e) {
        print("Lỗi upload ảnh lên Cloudinary: $e");
        throw Exception("Tải ảnh lên thất bại.");
      }
    }
    final List<String>? parsedHashtags = HashtagUtils.parseHashtags(hashtagInput);
    final DocumentReference postDocRef = _postsCollection.doc();
    final Map<String, dynamic> postData = {
      'postId': postDocRef.id,
      'userId': currentUser.uid,
      'content': content,
      'imageUrl': imageUrl,
      'hashtag': parsedHashtags,
      'location': location,
      'createdAt': Timestamp.now(),
      'editedAt': null,
      'likeCount': 0,
      'commentCount': 0,
      'status': status ?? 'public',
    };
    await postDocRef.set(postData);
    print("Post added: ${postDocRef.id}");
  }

  Future<void> deletePost(String postId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("User not logged in");
    final postRef = _postsCollection.doc(postId);
    final postSnapshot = await postRef.get();
    if (!postSnapshot.exists) {
      print("Bài viết không tồn tại để xóa: $postId");
      return;
    }
    if (postSnapshot.get('userId') != currentUser.uid) {
      throw Exception("Không có quyền xóa bài viết này!");
    }
    await postRef.delete();
    print("Post deleted from Firestore: $postId");
  }

  Future<void> editPost({
    required String postId,
    required String content,
    String? hashtagInput,
    GeoPoint? location,
    String? status,
    File? newImageFile,
    bool removeExistingImage = false,
    required String? existingImageUrl,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("User not logged in");
    final postRef = _postsCollection.doc(postId);
    final postSnapshot = await postRef.get();
    if (!postSnapshot.exists) throw Exception("Bài viết không tồn tại!");
    if (postSnapshot.get('userId') != currentUser.uid) throw Exception("Không có quyền chỉnh sửa!");
    String? finalImageUrl = existingImageUrl;
    if (newImageFile != null) {
      if (_cloudinaryUploadPreset == null || _cloudinaryUploadPreset!.isEmpty) throw Exception("Chưa cấu hình PRESET");
      try {
        print("Uploading new image for post $postId...");
        CloudinaryResponse response = await _cloudinaryPublic.uploadFile(
          CloudinaryFile.fromFile(newImageFile.path, folder: 'post_images/${currentUser.uid}', resourceType: CloudinaryResourceType.Image),
          uploadPreset: _cloudinaryUploadPreset,
        );
        finalImageUrl = response.secureUrl;
        print("New image uploaded: $finalImageUrl");
      } catch (e) {
        print("Lỗi upload ảnh mới khi sửa post: $e");
        throw Exception("Tải ảnh lên thất bại.");
      }
    }
    else if (removeExistingImage) {
      finalImageUrl = null;
      print("Image URL removed from post: $postId");
    }
    final List<String>? parsedHashtags = HashtagUtils.parseHashtags(hashtagInput);
    final Map<String, dynamic> updateData = {
      'content': content,
      'hashtag': parsedHashtags,
      'location': location,
      'status': status ?? postSnapshot.get('status'),
      'editedAt': Timestamp.now(),
      'imageUrl': finalImageUrl,
    };
    await postRef.update(updateData);
    print("Post updated successfully in Firestore: $postId");
  }

  Future<String?> getCurrentUserReaction(String postId, String userId) async {
    if (postId.isEmpty || userId.isEmpty) return null;
    try {
      // Đổi tên subcollection từ 'likes' thành 'reactions'
      final doc = await _postsCollection.doc(postId).collection('reactions').doc(userId).get();
      if (doc.exists) {
        return doc.get('reaction') as String?; // Trả về tên của reaction
      }
      return null;
    } catch (e) {
      print("Lỗi kiểm tra reaction: $e");
      return null;
    }
  }

  Future<void> setReaction(String postId, String userId, String? newReaction) async {
    if (postId.isEmpty || userId.isEmpty) throw ArgumentError("ID không được rỗng");
    if (newReaction != null && !supportedReactions.contains(newReaction)) {
      throw ArgumentError("Cảm xúc '$newReaction' không được hỗ trợ.");
    }

    final postDocRef = _postsCollection.doc(postId);
    final reactionDocRef = postDocRef.collection('reactions').doc(userId);

    try {
      await _firestore.runTransaction((transaction) async {
        DocumentSnapshot postSnap = await transaction.get(postDocRef);
        if (!postSnap.exists) throw Exception("Post không tồn tại");

        Map<String, dynamic> postData = postSnap.data() as Map<String, dynamic>;
        Map<String, dynamic> updates = {}; // Các trường cần update cho post

        // 1. Kiểm tra và khởi tạo 'reactionCounts' nếu chưa có
        if (!postData.containsKey('reactionCounts')) {
          updates['reactionCounts'] = {}; // Tạo trường này là một Map rỗng
        }

        // 2. Kiểm tra và khởi tạo 'totalReactionCount' nếu chưa có
        if (!postData.containsKey('totalReactionCount')) {
          updates['totalReactionCount'] = 0; // Tạo trường này với giá trị 0
        }

        // Lấy reaction hiện tại của user
        DocumentSnapshot reactionSnap = await transaction.get(reactionDocRef);
        String? oldReaction = reactionSnap.exists ? reactionSnap.get('reaction') : null;

        // Nếu reaction không đổi thì không làm gì cả
        if (oldReaction == newReaction) return;

        // 1. Xử lý reaction CŨ (nếu có)
        if (oldReaction != null) {
          // Giảm 1 reaction cũ
          updates['reactionCounts.$oldReaction'] = FieldValue.increment(-1);
        }

        // 2. Xử lý reaction MỚI (nếu có)
        if (newReaction != null) {
          // Ghi vào doc reaction của user
          transaction.set(reactionDocRef, {'reaction': newReaction, 'createdAt': Timestamp.now()});
          // Tăng 1 reaction mới
          updates['reactionCounts.$newReaction'] = FieldValue.increment(1);
        } else {
          // Nếu newReaction là null, tức là gỡ bỏ
          transaction.delete(reactionDocRef);
        }

        // 3. Cập nhật TotalReactionCount
        if (oldReaction != null && newReaction == null) {
          // Gỡ bỏ (giảm 1)
          updates['totalReactionCount'] = FieldValue.increment(-1);
        } else if (oldReaction == null && newReaction != null) {
          // Thêm mới (tăng 1)
          updates['totalReactionCount'] = FieldValue.increment(1);
        }
        // (Nếu thay đổi từ reaction này sang reaction khác thì total không đổi)

        // 4. Commit transaction
        transaction.update(postDocRef, updates);
      });
    } catch (e) {
      print("Lỗi khi set reaction: $e");
      throw Exception("Không thể cập nhật cảm xúc.");
    }
  }

  Future<List<Post>> getRecentPostsForTrends({int limit = 100}) async {
    final snapshot = await _postsCollection
        .where('status', isEqualTo: 'public')
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();

    return snapshot.docs.map((doc) => Post.fromFirestore(doc)).toList();
  }

  /// Báo cáo một bài viết (Tạo document trong collection 'reports')
  Future<void> reportPost({
    required Post post, // Bài viết bị báo cáo
    required UserModel reporter, // Người báo cáo (user hiện tại)
    required String offenderUsername, // Tên của người vi phạm
    required String reason, // Lý do báo cáo
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null || currentUser.uid != reporter.uid) {
      throw Exception("Người dùng chưa đăng nhập hoặc thông tin không khớp!");
    }
    // Ngăn người dùng tự báo cáo bài viết của mình
    if (post.userId == reporter.uid) {
      throw Exception("Bạn không thể tự báo cáo bài viết của mình.");
    }

    // Tham chiếu đến collection 'reports'
    final reportRef = _firestore.collection('reports').doc();

    // Tạo đối tượng ReportModel
    final reportData = ReportModel(
      reportId: reportRef.id,
      createdAt: Timestamp.now(),
      status: ReportStatus.pending, // Trạng thái chờ xử lý
      reason: reason,

      // Thông tin người báo cáo
      reporterInfo: ReporterInfo(
        userId: reporter.uid,
        username: reporter.username,
      ),

      // Thông tin bài viết (sao chép nhanh)
      postInfo: PostInfo(
        postId: post.postId,
        contentSnapshot: post.content, // Lưu lại nội dung
        imageUrl: post.imageUrl,
      ),

      // Thông tin người vi phạm
      offenderInfo: OffenderInfo(
        userId: post.userId,
        username: offenderUsername, // Lấy từ post_card
      ),

      adminNotes: null,
      resolvedBy: null,
    );

    // Lưu document vào collection 'reports'
    await reportRef.set(reportData.toFirestore());
    print("Post reported: ${post.postId} by ${reporter.uid}. Report ID: ${reportRef.id}");
  }


  // ... (Các hàm getUserDetails, checkIfUserLikedPost, toggleLike giữ nguyên) ...
  Future<DocumentSnapshot> getUserDetails(String userId) {
    if (userId.isEmpty) {
      print("Cảnh báo: getUserDetails được gọi với userId rỗng!");
      return Future.error(ArgumentError("User ID cannot be empty"));
    }
    return _firestore.collection('users').doc(userId).get();
  }
  Future<bool> checkIfUserLikedPost(String postId, String userId) async {
    if (postId.isEmpty || userId.isEmpty) return false;
    try {
      final doc = await _postsCollection.doc(postId).collection('likes').doc(userId).get();
      return doc.exists;
    } catch (e) { print("Lỗi kiểm tra like post: $e"); return false; }
  }
  Future<void> toggleLike(String postId, String userId, bool isCurrentlyLiked) async {
    if (postId.isEmpty || userId.isEmpty) throw ArgumentError("Post ID and User ID cannot be empty");
    final likeDocRef = _postsCollection.doc(postId).collection('likes').doc(userId);
    final postDocRef = _postsCollection.doc(postId);
    try {
      await _firestore.runTransaction((transaction) async {
        DocumentSnapshot postSnap = await transaction.get(postDocRef);
        if (!postSnap.exists) throw Exception("Post not found during like toggle");
        DocumentSnapshot likeSnap = await transaction.get(likeDocRef);
        if (likeSnap.exists) {
          if(isCurrentlyLiked){
            transaction.delete(likeDocRef);
            transaction.update(postDocRef, {'likeCount': FieldValue.increment(-1)});
          } else {
            print("Warning: toggleLike called with isCurrentlyLiked=false but like exists.");
          }
        } else {
          if(!isCurrentlyLiked){
            transaction.set(likeDocRef, {'likedAt': Timestamp.now()});
            transaction.update(postDocRef, {'likeCount': FieldValue.increment(1)});
          } else {
            print("Warning: toggleLike called with isCurrentlyLiked=true but like does not exist.");
          }
        }
      });
    } catch (e) {
      print("Lỗi khi toggle like post: $e");
      throw Exception("Không thể cập nhật lượt thích.");
    }
  }
}
