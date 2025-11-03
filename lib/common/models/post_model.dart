import 'package:cloud_firestore/cloud_firestore.dart';

class Post {
  final String postId;
  final String userId;
  final String content;
  final String? imageUrl;
  final List<String>? hashtag;
  final GeoPoint? location;
  final Timestamp createdAt;
  final Timestamp? editedAt;
  final int commentCount;
  final String status;
  final Map<String, int> reactionCounts;
  final int totalReactionCount;

  Post({
    required this.postId,
    required this.userId,
    required this.content,
    this.imageUrl,
    this.hashtag,
    this.location,
    required this.createdAt,
    this.editedAt,
    required this.commentCount,
    required this.status,
    required this.reactionCounts,
    required this.totalReactionCount,
  });

  // Factory constructor để tạo Post từ một DocumentSnapshot của Firestore
  factory Post.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    List<String>? parsedHashtags;
    if (data['hashtag'] != null && data['hashtag'] is List) {
      List<dynamic> rawList = data['hashtag'] as List<dynamic>;
      parsedHashtags = rawList
          .whereType<String>()
          .map((item) => item)
          .toList();
      if (parsedHashtags.isEmpty) parsedHashtags = null;
    }

    final rawCounts = data['reactionCounts'];
    final Map<String, int> parsedCounts;
    if (rawCounts is Map) {
      // Đảm bảo tất cả value là int, phòng trường hợp lỗi dữ liệu
      parsedCounts = rawCounts.map((key, value) => MapEntry(key.toString(), (value as num? ?? 0).toInt()));
    } else {
      parsedCounts = {}; // Mặc định là Map rỗng nếu không có
    }

    return Post(
      postId: doc.id,
      userId: data['userId'] ?? '',
      content: data['content'] ?? '',
      imageUrl: data['imageUrl'],
      hashtag: parsedHashtags, //
      location: data['location'],
      createdAt: data['createdAt'] ?? Timestamp.now(),
      editedAt: data['editedAt'] as Timestamp?,
      reactionCounts: parsedCounts,
      totalReactionCount: (data['totalReactionCount'] as num? ?? 0).toInt(),
      commentCount: data['commentCount'] ?? 0,
      status: data['status'] ?? 'public',
    );
  }

  // Hàm toFirestore (nếu bạn cần)
  Map<String, dynamic> toFirestore() {
    return {
      'postId': postId,
      'userId': userId,
      'content': content,
      'imageUrl': imageUrl,
      'hashtag': hashtag,
      'location': location,
      'createdAt': createdAt,
      'editedAt': editedAt,
      'reactionCounts': reactionCounts,
      'totalReactionCount': totalReactionCount,
      'commentCount': commentCount,
      'status': status,
    };
  }
}

