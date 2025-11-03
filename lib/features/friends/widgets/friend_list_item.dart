import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/friends/providers/friends_provider.dart';
import 'package:wislite/features/profile/screens/profile_page.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';


// Enum để xác định ngữ cảnh hiển thị (giữ nguyên)
enum FriendListItemType { suggestion, request, sentRequest, friend }

class FriendListItem extends StatelessWidget {
  final UserModel user;
  final FriendListItemType type;

  const FriendListItem({super.key, required this.user, required this.type});

  @override
  Widget build(BuildContext context) {
    final userDataProvider = context.watch<UserDataProvider>();
    final specificUserData = userDataProvider.getUser(user.uid);

    // Xử lý loading cho thông tin user (nếu chưa có trong cache)
    if (specificUserData == null) {
      // Yêu cầu tải dữ liệu sau khi build frame này hoàn tất
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted) {
          context.read<UserDataProvider>().fetchUserIfNeeded(user.uid);
        }
      });
      // Hiển thị trạng thái loading tạm thời
      return const ListTile(
        leading: CircleAvatar(radius: 28, child: CircularProgressIndicator(strokeWidth: 2.0)),
        title: Text("Đang tải..."),
        trailing: SizedBox(width: 80),
      );
    }

    // Nếu đã có thông tin user, hiển thị ListTile đầy đủ
    return InkWell(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProfilePage(userId: user.uid)),
        );
      },
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
        child: Row(
          children: [
            CircleAvatar(
              radius: 28,
              backgroundImage: (specificUserData.avatarUrl != null && specificUserData.avatarUrl!.isNotEmpty)
                  ? NetworkImage(specificUserData.avatarUrl!) : null,
              child: (specificUserData.avatarUrl == null || specificUserData.avatarUrl!.isEmpty)
                  ? const Icon(Icons.person) : null,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(specificUserData.username, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                  // Sửa lỗi: UserModel dùng 'bio', không phải 'description'
                  if (specificUserData.description != null && specificUserData.description!.isNotEmpty)
                    Text(specificUserData.description!, maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: Colors.grey[600])),
                ],
              ),
            ),
            const SizedBox(width: 16),
            _buildActionButton(context),
          ],
        ),
      ),
    );
  }

  /// Hiển thị nút bấm dựa trên loại item được truyền vào
  Widget _buildActionButton(BuildContext context) {
    // Luôn đọc provider để gọi hàm khi cần
    final provider = context.read<FriendsProvider>();

    switch (type) {
      case FriendListItemType.suggestion:
      // Lấy trạng thái pending_sent TỪ PROVIDER (nếu cần hiển thị nút Hủy)
      // Cách đơn giản hơn là chỉ hiện nút Kết bạn
        return ElevatedButton.icon(
          onPressed: () => provider.sendRequest(user),
          icon: const Icon(Icons.person_add, size: 18),
          label: const Text('Kết bạn'),
          style: ElevatedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), // Giảm padding
            textStyle: const TextStyle(fontSize: 13), // Giảm cỡ chữ
          ),
        );
      case FriendListItemType.sentRequest: // Lời mời đã gửi
        return OutlinedButton(
          onPressed: () => provider.cancelRequest(user), // Gọi hàm hủy
          child: const Text('Hủy'), // Hiển thị nút Hủy
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8), // Giảm padding
            textStyle: const TextStyle(fontSize: 13), // Giảm cỡ chữ
          ),
        );
      case FriendListItemType.request:
      // Cần thêm nút Từ chối
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: () => provider.acceptRequest(user),
              child: const Text('Chấp nhận'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                textStyle: const TextStyle(fontSize: 13),
              ),
            ),
            // Nút từ chối (có thể gọi hàm removeFriend hoặc tạo hàm declineRequest)
            IconButton(
              icon: Icon(Icons.close, color: Colors.grey[600]),
              tooltip: 'Từ chối',
              padding: const EdgeInsets.all(4), // Giảm padding IconButton
              constraints: const BoxConstraints(), // Bỏ giới hạn kích thước mặc định
              onPressed: () => provider.removeFriend(user), // Tạm dùng removeFriend
            ),
          ],
        );

      case FriendListItemType.friend:
        return OutlinedButton(
          onPressed: () => provider.removeFriend(user),
          child: const Text('Hủy bạn'),
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            textStyle: const TextStyle(fontSize: 13),
            side: BorderSide(color: Colors.grey.shade400), // Màu border nhạt hơn
            foregroundColor: Colors.grey[700], // Màu chữ
          ),
        );
      default:
        return const SizedBox.shrink();
    }
  }
}

