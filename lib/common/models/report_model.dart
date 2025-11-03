import 'package:cloud_firestore/cloud_firestore.dart';

// Enum để quản lý trạng thái báo cáo
enum ReportStatus { pending, resolved, dismissed }

// --- Helper class cho thông tin người báo cáo ---
class ReporterInfo {
  final String userId;
  final String username;

  ReporterInfo({required this.userId, required this.username});

  // Convert từ Map (Firestore)
  factory ReporterInfo.fromMap(Map<String, dynamic> map) {
    return ReporterInfo(
      userId: map['userId'] ?? '',
      username: map['username'] ?? 'Người dùng ẩn danh',
    );
  }
  // Convert sang Map (để lưu vào Firestore)
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'username': username,
    };
  }
}

// --- Helper class cho thông tin bài viết bị báo cáo ---
class PostInfo {
  final String postId;
  final String contentSnapshot;
  final String? imageUrl;

  PostInfo({required this.postId, required this.contentSnapshot, this.imageUrl});

  factory PostInfo.fromMap(Map<String, dynamic> map) {
    return PostInfo(
      postId: map['postId'] ?? '',
      contentSnapshot: map['contentSnapshot'] ?? '[Nội dung không có]',
      imageUrl: map['imageUrl'],
    );
  }
  Map<String, dynamic> toMap() {
    return {
      'postId': postId,
      'contentSnapshot': contentSnapshot,
      'imageUrl': imageUrl,
    };
  }
}

// --- Helper class cho thông tin người vi phạm ---
class OffenderInfo {
  final String userId;
  final String username;

  OffenderInfo({required this.userId, required this.username});

  factory OffenderInfo.fromMap(Map<String, dynamic> map) {
    return OffenderInfo(
      userId: map['userId'] ?? '',
      username: map['username'] ?? 'Người dùng bị báo cáo',
    );
  }
  Map<String, dynamic> toMap() {
    return {
      'userId': userId,
      'username': username,
    };
  }
}

// --- Model chính: ReportModel ---
class ReportModel {
  final String reportId;
  final Timestamp createdAt;
  final ReportStatus status;
  final String reason;

  final ReporterInfo reporterInfo;
  final PostInfo postInfo;
  final OffenderInfo offenderInfo;

  final String? adminNotes; // Ghi chú của Admin
  final String? resolvedBy; // ID của Admin đã xử lý

  ReportModel({
    required this.reportId,
    required this.createdAt,
    required this.status,
    required this.reason,
    required this.reporterInfo,
    required this.postInfo,
    required this.offenderInfo,
    this.adminNotes,
    this.resolvedBy,
  });

  // Factory constructor từ Firestore
  factory ReportModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;

    // Chuyển đổi String từ Firestore sang Enum
    ReportStatus parsedStatus = ReportStatus.pending;
    switch (data['status']) {
      case 'resolved':
        parsedStatus = ReportStatus.resolved;
        break;
      case 'dismissed':
        parsedStatus = ReportStatus.dismissed;
        break;
      default:
        parsedStatus = ReportStatus.pending;
    }

    return ReportModel(
      reportId: doc.id,
      createdAt: data['createdAt'] ?? Timestamp.now(),
      status: parsedStatus,
      reason: data['reason'] ?? 'Không có lý do',
      // Parse các object con
      reporterInfo: ReporterInfo.fromMap(data['reporterInfo'] ?? {}),
      postInfo: PostInfo.fromMap(data['postInfo'] ?? {}),
      offenderInfo: OffenderInfo.fromMap(data['offenderInfo'] ?? {}),
      // Các trường của Admin
      adminNotes: data['adminNotes'],
      resolvedBy: data['resolvedBy'],
    );
  }

  // Hàm toFirestore (để tạo báo cáo mới)
  Map<String, dynamic> toFirestore() {
    return {
      // reportId không cần thêm vì nó là ID của doc
      'createdAt': createdAt,
      'status': status.name, // Lưu enum dưới dạng String (pending, resolved,...)
      'reason': reason,
      'reporterInfo': reporterInfo.toMap(),
      'postInfo': postInfo.toMap(),
      'offenderInfo': offenderInfo.toMap(),
      'adminNotes': adminNotes,
      'resolvedBy': resolvedBy,
    };
  }
}
