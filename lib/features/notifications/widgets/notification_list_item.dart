import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:wislite/common/models/notification_model.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:wislite/features/notifications/providers/notification_provider.dart';
import 'package:wislite/features/post/screens/post_detail_page.dart'; // Để điều hướng đến post
import 'package:wislite/features/profile/screens/profile_page.dart'; // Để điều hướng đến profile
// Import PostService/PostProvider nếu cần lấy Post object đầy đủ
// import 'package:wislite/features/home/services/post_service.dart';
// import 'package:wislite/common/models/post_model.dart';

class NotificationListItem extends StatelessWidget {
  final NotificationModel notification;

  const NotificationListItem({super.key, required this.notification});

  // Hàm xử lý điều hướng khi nhấn vào thông báo
  void _handleTap(BuildContext context) {
    final provider = context.read<NotificationProvider>();

    // 1. Đánh dấu là đã đọc (Optimistic UI đã làm, gọi service ở đây)
    // Chỉ đánh dấu đọc nếu nó chưa đọc
    if (!notification.read) {
      provider.markAsRead(notification.notificationId);
    }

    // 2. Điều hướng dựa trên loại thông báo
    switch (notification.type) {
      case NotificationType.likePost:
      case NotificationType.commentPost:
      case NotificationType.replyComment:
        if (notification.postId != null) {
          // TODO: Cần lấy Post object đầy đủ để truyền vào PostDetailPage
          print("Navigate to Post Detail: ${notification.postId}");
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
              content: Text('TODO: Navigate to post ${notification.postId}')));
        }
        break;
      case NotificationType.friendRequest:
      case NotificationType.acceptFriend:
      // Điều hướng đến trang Profile của người gửi/chấp nhận
        if (notification.fromUserId != null) {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (_) => ProfilePage(userId: notification.fromUserId!)),
          );
        }
        break;
      case NotificationType.systemWarning:
      case NotificationType.unknown:
      default:
        print("Notification type has no tap action.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Xác định màu nền dựa trên trạng thái 'read'
    final backgroundColor = notification.read
        ? theme.canvasColor // Màu nền bình thường nếu đã đọc
        : theme.primaryColor.withOpacity(0.05); // Màu nhạt nếu chưa đọc

    // Bọc bằng Dismissible
    return Dismissible(
      key: ValueKey(notification.notificationId), // Key duy nhất cho mỗi item
      direction: DismissDirection.endToStart, // Chỉ cho phép vuốt từ phải sang trái

      onDismissed: (direction) {
        context
            .read<NotificationProvider>()
            .deleteNotification(notification.notificationId);
      },

      // Nền đỏ hiển thị phía sau khi vuốt
      background: Container(
        color: Colors.red[100],
        padding: const EdgeInsets.symmetric(horizontal: 20.0),
        alignment: Alignment.centerRight,
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Xóa',
                style: TextStyle(
                    color: Colors.white, fontWeight: FontWeight.bold)),
            SizedBox(width: 8),
            Icon(Icons.delete_outline, color: Colors.white),
          ],
        ),
      ),

      // Nội dung của thông báo (widget cũ)
      child: InkWell(
        // Dùng InkWell để có hiệu ứng khi nhấn
        onTap: () => _handleTap(context),
        child: Container(
          color: backgroundColor,
          padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 12.0),
          // Truyền context vào
          child: _buildNotificationContent(context, theme),
        ),
      ),
    );
  }

  /// Chọn nội dung hiển thị dựa trên loại thông báo
  Widget _buildNotificationContent(BuildContext context, ThemeData theme) {
    switch (notification.type) {
      case NotificationType.systemWarning:
        return _buildSystemWarningItem(theme);
      case NotificationType.likePost:
      case NotificationType.commentPost:
      case NotificationType.replyComment:
      case NotificationType.friendRequest:
      case NotificationType.acceptFriend:
      default: // Bao gồm cả 'unknown'
        return _buildUserInteractionItem(context, theme);
    }
  }

  /// [MỚI] Giao diện cho thông báo hệ thống/cảnh cáo
  Widget _buildSystemWarningItem(ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar (Icon cảnh cáo)
        CircleAvatar(
          radius: 24,
          backgroundColor: Colors.amber[100],
          child: Icon(
            Icons.admin_panel_settings_outlined,
            color: Colors.amber[800],
            size: 28,
          ),
        ),
        const SizedBox(width: 12),
        // Nội dung thông báo
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Title (Tiêu đề)
              Text(
                notification.title ?? 'Thông báo từ Quản trị viên',
                style:
                const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
              ),
              const SizedBox(height: 2),
              // Body (Nội dung)
              Text(
                notification.body ?? 'Bạn có một thông báo mới từ hệ thống.',
                style: theme.textTheme.bodyMedium?.copyWith(fontSize: 15),
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Thời gian
              Text(
                TimeUtils.getTimeAgo(notification.createdAt),
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        // Dấu chấm xanh báo chưa đọc
        if (!notification.read)
          Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 4.0),
            child: CircleAvatar(radius: 5, backgroundColor: theme.primaryColor),
          ),
      ],
    );
  }

  /// [CŨ] Giao diện cho thông báo tương tác người dùng
  Widget _buildUserInteractionItem(BuildContext context, ThemeData theme) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Avatar của người gửi thông báo
        GestureDetector(
          onTap: () {
            if (notification.fromUserId != null) {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) =>
                        ProfilePage(userId: notification.fromUserId!)),
              );
            }
          },
          child: CircleAvatar(
            radius: 24,
            backgroundImage: (notification.fromAvatarUrl != null &&
                notification.fromAvatarUrl!.isNotEmpty)
                ? CachedNetworkImageProvider(notification.fromAvatarUrl!)
                : null,
            child: (notification.fromAvatarUrl == null ||
                notification.fromAvatarUrl!.isEmpty)
                ? const Icon(Icons.person, size: 24)
                : null,
          ),
        ),
        const SizedBox(width: 12),
        // Nội dung thông báo và thời gian
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Nội dung thông báo (dùng RichText để làm đậm tên)
              RichText(
                text: TextSpan(
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(fontSize: 15), // Style mặc định
                  children: <TextSpan>[
                    TextSpan(
                      text: notification.fromUsername ?? 'Ai đó', // Thêm fallback
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    TextSpan(text: _getMessageText()), // Lấy phần còn lại
                  ],
                ),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 4),
              // Thời gian
              Text(
                TimeUtils.getTimeAgo(notification.createdAt),
                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
              ),
            ],
          ),
        ),
        // Dấu chấm xanh báo chưa đọc (tùy chọn)
        if (!notification.read)
          Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 4.0),
            child: CircleAvatar(radius: 5, backgroundColor: theme.primaryColor),
          ),
      ],
    );
  }

  // Hàm helper để lấy phần nội dung chính của thông báo (chỉ cho tương tác user)
  String _getMessageText() {
    switch (notification.type) {
      case NotificationType.likePost:
        return ' đã thích bài viết của bạn.';
      case NotificationType.commentPost:
        return ' đã bình luận về bài viết: "${notification.commentContentSnippet ?? '...'}"';
      case NotificationType.replyComment:
        return ' đã trả lời bình luận: "${notification.commentContentSnippet ?? '...'}"';
      case NotificationType.friendRequest:
        return ' đã gửi lời mời kết bạn.';
      case NotificationType.acceptFriend:
        return ' đã chấp nhận lời mời kết bạn.';
      case NotificationType.systemWarning: // Không nên được gọi ở đây
      case NotificationType.unknown:
      default:
        return ' đã tương tác với bạn.';
    }
  }
}

