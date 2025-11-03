import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/admin/providers/admin_provider.dart';
import 'package:wislite/features/admin/widgets/user_status_dialog.dart';

class UserManagementTab extends StatelessWidget {
  const UserManagementTab({super.key});

  @override
  Widget build(BuildContext context) {
    // Lắng nghe AdminProvider đã được tạo bởi AdminDashboardPage
    final provider = context.watch<AdminProvider>();

    if (provider.isLoadingUsers && provider.allUsers.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.allUsers.isEmpty) {
      return const Center(
        child: Text(
          'Không tìm thấy người dùng nào.',
          style: TextStyle(fontSize: 16, color: Colors.grey),
        ),
      );
    }


    // Hiển thị danh sách người dùng
    return ListView.builder(
      itemCount: provider.allUsers.length,
      itemBuilder: (context, index) {
        final user = provider.allUsers[index];
        return Card(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: ListTile(
            leading: CircleAvatar(
              backgroundImage: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                  ? NetworkImage(user.avatarUrl!)
                  : null,
              child: (user.avatarUrl == null || user.avatarUrl!.isEmpty)
                  ? const Icon(Icons.person)
                  : null,
            ),
            title: Text(user.username),
            subtitle: Text(user.email),
            trailing: _buildStatusChip(user.status), // Chip trạng thái
            onTap: () {
              // Mở Dialog để cập nhật trạng thái
              _showUserStatusDialog(context, provider, user);
            },
          ),
        );
      },
    );
  }

  // Hàm helper tạo Chip trạng thái
  Widget _buildStatusChip(UserStatus status) {
    Color chipColor;
    String label;
    IconData icon;

    switch (status) {
      case UserStatus.active:
        chipColor = Colors.green;
        label = 'Active';
        icon = Icons.check_circle;
        break;
      case UserStatus.suspended:
        chipColor = Colors.orange;
        label = 'Suspended';
        icon = Icons.pause_circle;
        break;
      case UserStatus.banned:
        chipColor = Colors.red;
        label = 'Banned';
        icon = Icons.gavel;
        break;
    }

    return Chip(
      avatar: Icon(icon, color: chipColor, size: 16),
      label: Text(label),
      labelStyle: TextStyle(color: chipColor, fontWeight: FontWeight.bold),
      backgroundColor: chipColor.withOpacity(0.1),
      side: BorderSide(color: chipColor.withOpacity(0.3)),
      padding: const EdgeInsets.symmetric(horizontal: 4),
    );
  }

  // Hàm mở Dialog
  void _showUserStatusDialog(BuildContext context, AdminProvider provider, UserModel user) {
    showDialog(
      context: context,
      // Quan trọng: Dùng ChangeNotifierProvider.value để
      // cung cấp provider cho Dialog (vì Dialog nằm trên một route khác)
      builder: (dialogContext) => ChangeNotifierProvider.value(
        value: provider,
        child: UserStatusDialog(user: user),
      ),
    );
  }
}

