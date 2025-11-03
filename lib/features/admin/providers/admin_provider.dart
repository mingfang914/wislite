import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/common/models/report_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/admin/services/admin_service.dart';

class AdminProvider with ChangeNotifier {
  final AdminService _adminService = AdminService();
  final FirebaseAuth _auth = FirebaseAuth.instance;

  StreamSubscription? _reportsSubscription;
  StreamSubscription? _usersSubscription;
  StreamSubscription? _authSubscription;

  List<ReportModel> _pendingReports = [];
  List<UserModel> _allUsers = [];

  bool _isLoadingReports = false;
  bool _isLoadingUsers = false;
  bool _isActionLoading = false;
  String? _error;

  List<ReportModel> get pendingReports => _pendingReports;
  List<UserModel> get allUsers => _allUsers;
  bool get isLoadingReports => _isLoadingReports;
  bool get isLoadingUsers => _isLoadingUsers;
  bool get isActionLoading => _isActionLoading;
  int get pendingReportCount => _pendingReports.length;
  String? get error => _error;

  AdminProvider() {
    print("AdminProvider created. Chờ lệnh để lắng nghe.");
    _authSubscription = _auth.authStateChanges().listen((user) {
      if (user != null) {
        _adminService.setAdminUserId(user.uid);
      } else {
        _adminService.setAdminUserId(null);
        _stopListening();
      }
    });
  }

  @override
  void dispose() {
    print("Disposing AdminProvider...");
    _authSubscription?.cancel();
    _stopListening();
    super.dispose();
  }

  void _stopListening() {
    _reportsSubscription?.cancel();
    _reportsSubscription = null;
    _usersSubscription?.cancel();
    _usersSubscription = null;
    _pendingReports = [];
    _allUsers = [];
    print("AdminProvider stopped listening.");
  }

  /// Bắt đầu lắng nghe TẤT CẢ stream
  void startListeners() {
    listenToPendingReports();
    listenToAllUsers();
  }

  /// Lắng nghe các báo cáo
  void listenToPendingReports() {
    if (_reportsSubscription != null) return; // Đã lắng nghe
    print("AdminProvider: Bắt đầu lắng nghe báo cáo...");
    _isLoadingReports = true;
    notifyListeners();

    _reportsSubscription = _adminService.getPendingReportsStream().listen(
          (reports) {
        _pendingReports = reports;
        _isLoadingReports = false;
        _error = null;
        notifyListeners();
      },
      onError: (err) {
        print("Lỗi khi lắng nghe báo cáo (AdminProvider): $err");
        _isLoadingReports = false;
        _error = "Không thể tải báo cáo.";
        notifyListeners();
      },
    );
  }

  /// [MỚI] Lắng nghe tất cả người dùng
  void listenToAllUsers() {
    if (_usersSubscription != null) return; // Đã lắng nghe
    print("AdminProvider: Bắt đầu lắng nghe danh sách người dùng...");
    _isLoadingUsers = true;
    notifyListeners();

    _usersSubscription = _adminService.getAllUsersStream().listen(
          (users) {
        _allUsers = users;
        _isLoadingUsers = false;
        _error = null;
        notifyListeners();
      },
      onError: (err) {
        print("Lỗi khi lắng nghe người dùng (AdminProvider): $err");
        _isLoadingUsers = false;
        _error = "Không thể tải danh sách người dùng.";
        notifyListeners();
      },
    );
  }

  // --- HÀNH ĐỘNG (Actions) ---

  // --- SỬA LỖI: Thay đổi kiểu của actionCallback ---
  Future<bool> _runAction(Future<void> Function() actionCallback) async {
    _isActionLoading = true;
    notifyListeners();
    try {
      // --- SỬA LỖI: Gọi hàm actionCallback() ---
      await actionCallback();
      return true; // Thành công
    } catch (e) {
      print("Lỗi thực hiện hành động Admin: $e");
      _error = e.toString();
      return false; // Thất bại
    } finally {
      _isActionLoading = false;
      notifyListeners();
    }
  }

  Future<bool> dismissReport(String reportId, String adminNotes) {
    return _runAction(
      // Các hàm gọi này vẫn giữ nguyên
            () => _adminService.dismissReport(reportId, adminNotes));
  }

  Future<bool> sendWarning(String userId, String reason, {String? reportId}) {
    return _runAction(
      // Các hàm gọi này vẫn giữ nguyên
            () => _adminService.sendSystemNotification(
          userId: userId,
          title: "Cảnh cáo từ Quản trị viên",
          body: reason,
          reportIdToResolve: reportId,
        ));
  }

  /// [MỚI] Hàm tổng quát để cập nhật trạng thái user
  Future<bool> updateUserStatus({
    required String userId,
    required UserStatus newStatus,
    required String reason,
    int? suspensionDays,
    String? reportIdToResolve,
  }) {
    // Validation nhỏ
    if (newStatus == UserStatus.suspended &&
        (suspensionDays == null || suspensionDays <= 0)) {
      _error = "Số ngày đình chỉ phải lớn hơn 0.";
      notifyListeners();
      return Future.value(false);
    }
    if (reason.isEmpty) {
      _error = "Cần có lý do để cập nhật trạng thái.";
      notifyListeners();
      return Future.value(false);
    }

    return _runAction(
      // Các hàm gọi này vẫn giữ nguyên
            () => _adminService.updateUserStatus(
          userId: userId,
          newStatus: newStatus,
          reason: reason,
          suspensionDays: suspensionDays,
          reportIdToResolve: reportIdToResolve,
        ));
  }
}

