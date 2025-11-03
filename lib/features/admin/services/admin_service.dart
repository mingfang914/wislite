import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wislite/common/models/notification_model.dart';
import 'package:wislite/common/models/report_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/notifications/services/notification_service.dart';

class AdminService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final NotificationService _notificationService = NotificationService();
  String? _adminUserId;

  void setAdminUserId(String? userId) {
    _adminUserId = userId;
  }


  /// Lấy stream các báo cáo đang chờ xử lý
  Stream<List<ReportModel>> getPendingReportsStream() {
    return _firestore
        .collection('reports')
        .where('status', isEqualTo: ReportStatus.pending.name)
        .orderBy('createdAt', descending: true)
        .limit(50) // Giới hạn 50 báo cáo gần nhất
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => ReportModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Bỏ qua một báo cáo
  Future<void> dismissReport(String reportId, String adminNotes) async {
    await _firestore.collection('reports').doc(reportId).update({
      'status': ReportStatus.dismissed.name,
      'adminNotes': adminNotes,
      'resolvedBy': _adminUserId,
    });
  }

  // --- QUẢN LÝ NGƯỜI DÙNG ---

  ///Lấy stream của TẤT CẢ người dùng để quản lý
  Stream<List<UserModel>> getAllUsersStream() {
    return _firestore
        .collection('users')
        .orderBy('createdAt', descending: true) // Sắp xếp theo ngày tạo
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .toList();
    });
  }

  /// Cập nhật trạng thái của người dùng (cấm, đình chỉ, gỡ cấm)
  Future<void> updateUserStatus({
    required String userId,
    required UserStatus newStatus,
    required String reason,
    int? suspensionDays,
    String? reportIdToResolve,
  }) async {
    final userRef = _firestore.collection('users').doc(userId);
    final batch = _firestore.batch();

    Timestamp? suspendedUntil;
    bool isNewViolation = false;

    // Tính toán thời gian đình chỉ
    if (newStatus == UserStatus.suspended && suspensionDays != null && suspensionDays > 0) {
      suspendedUntil = Timestamp.fromDate(
        DateTime.now().add(Duration(days: suspensionDays)),
      );
      isNewViolation = true;
    } else if (newStatus == UserStatus.banned) {
      isNewViolation = true;
      suspendedUntil = null; // Cấm vĩnh viễn, không cần thời gian
    } else if (newStatus == UserStatus.active) {
      suspendedUntil = null; // Gỡ cấm/Gỡ đình chỉ
    }

    // Chuẩn bị dữ liệu cập nhật
    Map<String, dynamic> userDataToUpdate = {
      'status': newStatus.name,
      'banReason': reason, // Luôn cập nhật lý do
      'suspendedUntil': suspendedUntil, // Cập nhật thời gian (hoặc null)
    };

    // Tăng số lần vi phạm nếu đây là vi phạm mới
    if (isNewViolation) {
      userDataToUpdate['violationCount'] = FieldValue.increment(1);
    }

    // Cập nhật document của user
    batch.update(userRef, userDataToUpdate);

    // Nếu hành động này đến từ một báo cáo, hãy đóng báo cáo đó
    if (reportIdToResolve != null) {
      final reportRef = _firestore.collection('reports').doc(reportIdToResolve);
      batch.update(reportRef, {
        'status': ReportStatus.resolved.name,
        'adminNotes': 'Đã xử lý: ${newStatus.name}. Lý do: $reason',
        'resolvedBy': _adminUserId,
      });
    }

    // Commit tất cả thay đổi
    await batch.commit();

    // Gửi thông báo cho người dùng (bất kể là cấm hay gỡ cấm)
    await sendSystemNotification(
      userId: userId,
      title: 'Cập nhật trạng thái tài khoản',
      body: 'Tài khoản của bạn đã được cập nhật: ${newStatus.name}. Lý do: $reason',
    );
  }

  /// Gửi thông báo cảnh cáo (hoặc thông báo hệ thống)
  Future<void> sendSystemNotification({
    required String userId,
    required String title,
    required String body,
    String? reportIdToResolve, // Tùy chọn: Đóng báo cáo sau khi gửi
  }) async {
    // 1. Gửi thông báo
    await _notificationService.sendNotification(
      toUserId: userId,
      title: title,
      body: body,
      type: NotificationType.systemWarning, // Một loại thông báo mới
    );

    // 2. Tăng số lần vi phạm (nếu là cảnh cáo)
    if (reportIdToResolve != null) {
      final batch = _firestore.batch();

      // Đóng báo cáo
      final reportRef = _firestore.collection('reports').doc(reportIdToResolve);
      batch.update(reportRef, {
        'status': ReportStatus.resolved.name,
        'adminNotes': 'Đã gửi cảnh cáo: $body',
        'resolvedBy': _adminUserId,
      });

      // Tăng số lần vi phạm
      final userRef = _firestore.collection('users').doc(userId);
      batch.update(userRef, {
        'violationCount': FieldValue.increment(1),
      });

      await batch.commit();
    }
  }
}

