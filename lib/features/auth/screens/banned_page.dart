import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/services/auth_service.dart';

class BannedPage extends StatelessWidget {
  final UserModel userModel;

  const BannedPage({super.key, required this.userModel});

  // Hàm helper để build nội dung thông báo
  Widget _buildBanDetails(BuildContext context) {
    // Lý do
    final reason = userModel.banReason ?? "Không có lý do cụ thể.";

    // Xử lý thời gian (nếu bị đình chỉ)
    String timeMessage = "";
    if (userModel.status == UserStatus.suspended && userModel.suspendedUntil != null) {
      final expires = userModel.suspendedUntil!.toDate();
      // Format ngày tháng cho dễ đọc
      final formattedDate = DateFormat('HH:mm \'ngày\' dd/MM/yyyy', 'vi_VN').format(expires);
      timeMessage = "Tài khoản của bạn bị đình chỉ cho đến:\n$formattedDate";
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text("Lý do:", style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: Colors.grey.shade100,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300)
          ),
          child: Text(
            reason,
            style: const TextStyle(fontSize: 15, fontStyle: FontStyle.italic),
          ),
        ),
        if (timeMessage.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text("Thời gian:", style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200)
            ),
            child: Text(
              timeMessage,
              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.orange),
              textAlign: TextAlign.center,
            ),
          ),
        ]
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Lấy tiêu đề dựa trên trạng thái
    final title = userModel.status == UserStatus.banned
        ? "Tài khoản đã bị cấm"
        : "Tài khoản đã bị đình chỉ";

    // WillPopScope ngăn người dùng nhấn 'Back' để vào app
    return WillPopScope(
      onWillPop: () async => false, // Không cho phép back
      child: Scaffold(
        backgroundColor: Colors.white,
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.gavel_rounded,
                  size: 80,
                  color: Colors.red.shade700,
                ),
                const SizedBox(height: 24),
                Text(
                  title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    color: Colors.red.shade700,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                const Text(
                  "Tài khoản của bạn đã vi phạm điều khoản dịch vụ của chúng tôi.",
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 16, color: Colors.black54),
                ),
                const SizedBox(height: 32),

                // Hiển thị chi tiết (Lý do, Thời gian)
                _buildBanDetails(context),

                const SizedBox(height: 40),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.black87,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                    onPressed: () async {
                      await AuthService().signOut();
                    },
                    child: const Text(
                      'Đăng xuất và quay về Đăng nhập',
                      style: TextStyle(fontSize: 16, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
