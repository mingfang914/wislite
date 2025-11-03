import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/common/models/user_model.dart';

class UserInfoHeader extends StatelessWidget {
  /// Widget này hiển thị avatar và tên của NGƯỜI DÙNG ĐANG ĐĂNG NHẬP.
  /// tự động lấy dữ liệu từ UserDataProvider.
  const UserInfoHeader({super.key});

  @override
  Widget build(BuildContext context) {
    // Lấy ID của người dùng hiện tại từ FirebaseAuth
    final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;

    // Nếu không có ai đăng nhập (trường hợp hiếm), không hiển thị gì
    if (currentUserId == null) {
      return const SizedBox.shrink();
    }

    // Sử dụng Consumer để lắng nghe UserDataProvider
    return Consumer<UserDataProvider>(
      builder: (context, userDataProvider, child) {
        // Lấy thông tin user từ cache của provider
        final UserModel? user = userDataProvider.getUser(currentUserId);

        // --- XỬ LÝ TRẠNG THÁI LOADING ---
        if (user == null) {
          if (!userDataProvider.isLoadingUser(currentUserId)) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                context.read<UserDataProvider>().fetchUserIfNeeded(currentUserId);
              }
            });
          }

          // Hiển thị giao diện loading tạm thời
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: Colors.grey[200],
                child: const Icon(Icons.person, size: 20, color: Colors.grey),
              ),
              const SizedBox(width: 12),
              Text(
                'Đang tải...',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                  color: Colors.grey[600],
                ),
              ),
            ],
          );
        }

        // --- DỮ LIỆU ĐÃ CÓ: HIỂN THỊ THÔNG TIN USER ---
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundImage: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                  ? CachedNetworkImageProvider(user.avatarUrl!)
                  : null,
              child: (user.avatarUrl == null || user.avatarUrl!.isEmpty)
                  ? const Icon(Icons.person, size: 20)
                  : null,
            ),
            const SizedBox(width: 12),
            Flexible(
              child: Text(
                user.username,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 16,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        );
      },
    );
  }
}