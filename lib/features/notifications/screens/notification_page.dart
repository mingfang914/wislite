import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/features/notifications/providers/notification_provider.dart';
import 'package:wislite/features/notifications/widgets/notification_list_item.dart';
import 'package:firebase_auth/firebase_auth.dart';


class NotificationPage extends StatefulWidget {
  const NotificationPage({super.key});

  @override
  State<NotificationPage> createState() => _NotificationPageState();
}

class _NotificationPageState extends State<NotificationPage> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Thêm listener để phát hiện cuộn đến cuối và tải thêm
    _scrollController.addListener(_scrollListener);
  }

  @override
  void dispose() {
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    super.dispose();
  }

  void _scrollListener() {
    // Kiểm tra xem đã cuộn gần đến cuối danh sách chưa
    if (_scrollController.position.pixels >=
        _scrollController.position.maxScrollExtent - 200) { // Tải trước 200px
      // Gọi hàm loadMore của provider
      context.read<NotificationProvider>().loadMoreNotifications();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Lắng nghe NotificationProvider
    final provider = context.watch<NotificationProvider>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Thông báo'),
        actions: [
          if (provider.notifications.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_sweep_outlined),
              tooltip: 'Xóa tất cả',
              onPressed: () {
                _showClearAllConfirmation(context); // Gọi dialog xác nhận
              },
            ),
          // Nút đánh dấu tất cả đã đọc (chỉ hiển thị nếu có thông báo chưa đọc)
          if (provider.unreadCount > 0)
            TextButton(
              onPressed: () => context.read<NotificationProvider>().markAllAsRead(),
              child: const Text('Đọc tất cả'),
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).primaryColor),
            )
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // Gọi lại hàm lắng nghe để tải lại trang đầu
          final userId = context.read<NotificationProvider>()._auth.currentUser?.uid;
          if (userId != null) {
            context.read<NotificationProvider>()._subscribeToNotifications(userId, reset: true);
          }
        },
        child: _buildNotificationList(provider),
      ),
    );
  }

  void _showClearAllConfirmation(BuildContext context) {
    final provider = context.read<NotificationProvider>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc muốn xóa TẤT CẢ thông báo? Hành động này không thể hoàn tác.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Hủy'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop(); // Đóng dialog trước
              try {
                await provider.clearAllNotifications();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đã xóa tất cả thông báo.'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Lỗi: Không thể xóa thông báo.'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  // Widget xây dựng danh sách thông báo
  Widget _buildNotificationList(NotificationProvider provider) {
    // Hiển thị loading ban đầu
    if (provider.isLoadingInitial && provider.notifications.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    // Hiển thị lỗi
    if (provider.error != null && provider.notifications.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(provider.error!, style: const TextStyle(color: Colors.red)),
        ),
      );
    }
    // Hiển thị khi không có thông báo
    if (provider.notifications.isEmpty) {
      return const Center(child: Text('Bạn chưa có thông báo nào.'));
    }

    // Hiển thị danh sách thông báo
    return ListView.builder(
      controller: _scrollController, // Gắn controller
      itemCount: provider.notifications.length + (provider.isLoadingMore ? 1 : 0),
      itemBuilder: (context, index) {
        // Item cuối cùng: Hiển thị loading more
        if (index == provider.notifications.length && provider.isLoadingMore) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        // Item thông báo
        if (index < provider.notifications.length) {
          final notification = provider.notifications[index];
          return NotificationListItem(notification: notification);
        }
        return const SizedBox.shrink(); // Trường hợp dự phòng
      },
    );
  }
}


extension NotificationProviderAccess on NotificationProvider {
  FirebaseAuth get _auth => FirebaseAuth.instance;
  void _subscribeToNotifications(String userId, {bool reset = true}) {
    print("Refresh requested in UI for $userId");
  }
}
