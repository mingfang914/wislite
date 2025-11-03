import 'package:flutter/material.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/services/auth_service.dart';

/// Một lớp phủ toàn màn hình, không thể tắt,
/// buộc người dùng phải đăng xuất.
class BannedOverlay extends StatelessWidget {
  final UserModel userModel;

  const BannedOverlay({super.key, required this.userModel});

  @override
  Widget build(BuildContext context) {
    // Lấy thông tin chi tiết từ userModel
    String title = 'Tài khoản của bạn đã bị cấm';
    String timeInfo = 'Vĩnh viễn';

    if (userModel.status == UserStatus.suspended) {
      title = 'Tài khoản của bạn đã bị đình chỉ';
      if (userModel.suspendedUntil != null) {
        // Tính thời gian còn lại
        final remaining = userModel.suspendedUntil!.toDate().difference(DateTime.now());
        if (remaining.isNegative) {
          timeInfo = 'Thời gian đình chỉ đã hết. Vui lòng đăng nhập lại.';
        } else {
          timeInfo = 'Thời gian còn lại: $remaining}';
        }
      } else {
        timeInfo = 'Tạm thời (không rõ thời hạn)';
      }
    }

    final reason = userModel.banReason ?? 'Không có lý do cụ thể. Vui lòng liên hệ hỗ trợ.';

    return Scaffold(
      // Bọc trong Scaffold để đảm bảo nó có theme
      // và che phủ cả AppBar/BottomNav
      backgroundColor: Colors.black.withOpacity(0.75),
      body: Center(
        child: Container(
          margin: const EdgeInsets.all(24.0),
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16.0),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.gavel_rounded,
                color: Colors.red[700],
                size: 64,
              ),
              const SizedBox(height: 16),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                'Lý do: $reason',
                style: const TextStyle(fontSize: 16, color: Colors.black54),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 8),
              Text(
                timeInfo,
                style: const TextStyle(
                  fontSize: 16,
                  color: Colors.black,
                  fontWeight: FontWeight.w500,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red[700],
                    padding: const EdgeInsets.symmetric(vertical: 12),
                  ),
                  // Chỉ có một lựa chọn: Đăng xuất
                  onPressed: () {
                    // Gọi AuthService để dọn dẹp và đăng xuất
                    AuthService().signOut();
                    // AuthWrapper sẽ tự động xử lý điều hướng về LoginPage
                  },
                  child: const Text(
                    'Đã hiểu & Đăng xuất',
                    style: TextStyle(fontSize: 16, color: Colors.white),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}