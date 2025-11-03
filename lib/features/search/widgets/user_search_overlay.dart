import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/common/models/chat_room_model.dart';
import 'package:wislite/features/search/providers/search_provider.dart';
import 'package:wislite/features/chat/providers/chat_provider.dart';
import 'package:wislite/features/profile/screens/profile_page.dart';
import 'package:wislite/features/chat/screens/chat_detail_page.dart';

/// Xác định mục đích của việc tìm kiếm user
enum SearchContext {
  friends, // Dùng trong tab Bạn bè, nhấn vào sẽ xem Profile
  chat     // Dùng trong tab Chat, nhấn vào sẽ bắt đầu Chat 1-1
}

class UserSearchOverlay extends StatefulWidget {
  final VoidCallback onClose;
  final SearchContext searchContext;

  const UserSearchOverlay({
    super.key,
    required this.onClose,
    required this.searchContext,
  });

  @override
  State<UserSearchOverlay> createState() => _UserSearchOverlayState();
}

class _UserSearchOverlayState extends State<UserSearchOverlay> {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Tự động focus vào ô tìm kiếm khi widget xuất hiện
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus(); // Kiểm tra mounted
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _focusNode.dispose();
    // Đảm bảo xóa kết quả tìm kiếm khi overlay bị hủy
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Chỉ xóa nếu widget còn tồn tại
        context.read<SearchProvider>().clearUserSearch();
      }
    });
    super.dispose();
  }

  /// Xử lý hành động khi người dùng nhấn vào một kết quả tìm kiếm
  void _handleUserTap(UserModel user) {
    widget.onClose(); // Đóng overlay trước khi thực hiện hành động

    // Dùng Future.delayed để đảm bảo frame hiện tại build xong
    Future.delayed(Duration.zero, () {
      if (!mounted) return;

      if (widget.searchContext == SearchContext.friends) {
        // Ngữ cảnh Bạn bè: Điều hướng đến trang cá nhân
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => ProfilePage(userId: user.uid)),
        );
      } else if (widget.searchContext == SearchContext.chat) {
        // Ngữ cảnh Chat: Bắt đầu cuộc trò chuyện 1-1 (có gửi tin nhắn khởi đầu)
        _startChat(user);
      }
    });
  }

  /// Hàm helper để bắt đầu hoặc mở cuộc trò chuyện 1-1 VÀ gửi tin nhắn khởi đầu
  Future<void> _startChat(UserModel otherUser) async {
    // Không cần setState ở đây
    final chatProvider = context.read<ChatProvider>();
    final currentUser = FirebaseAuth.instance.currentUser;

    // Kiểm tra các điều kiện cơ bản
    if (currentUser == null) return;
    if (currentUser.uid == otherUser.uid) {
      if (!mounted) return; // Kiểm tra trước khi dùng context
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bạn không thể bắt đầu trò chuyện với chính mình.'), backgroundColor: Colors.orange),
      );
      return;
    }

    try {
      // Gọi hàm startChatWithFriend VỚI sendInitialMessage: true
      final chatId = await chatProvider.startChatWithFriend(
        otherUser.uid,
        sendInitialMessage: true,
      );

      if (!mounted) return;

      // Đóng loading dialog nếu có
      // Navigator.of(context).pop();

      // Tạo ChatRoomModel tạm thời để điều hướng
      final chatRoom = ChatRoomModel(
        chatId: chatId,
        isGroup: false,
        members: [currentUser.uid, otherUser.uid]..sort(),
        lastMessage: "Xin chào! Mình tìm thấy bạn từ email!", // Tin nhắn khởi đầu
        updatedAt: Timestamp.now(),
        chatName: null,
        chatAvatarUrl: null,
      );

      // Điều hướng đến trang chi tiết cuộc trò chuyện
      Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ChatDetailPage(chatId: chatId, chatRoom: chatRoom)),
      );

    } catch (e) {
      // Quan trọng: Kiểm tra mounted SAU await (hoặc trước khi dùng context trong catch)
      if (!mounted) return;

      // Đóng loading dialog nếu có
      // Navigator.of(context).pop();

      print("Lỗi _startChat: $e");
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không thể bắt đầu cuộc trò chuyện: $e'), backgroundColor: Colors.red),
      );
    }
  }


  @override
  Widget build(BuildContext context) {
    // Lắng nghe SearchProvider để cập nhật UI khi có kết quả
    final searchProvider = context.watch<SearchProvider>();
    final theme = Theme.of(context);

    return Positioned.fill(
      child: Material(
        color: Colors.black.withOpacity(0.6), // Nền mờ phía sau
        child: Column(
          children: [
            // Thanh tìm kiếm ở trên cùng
            Container(
              color: theme.scaffoldBackgroundColor,
              padding: EdgeInsets.only(
                top: MediaQuery.of(context).padding.top, // Padding cho status bar
                left: 8.0, right: 8.0, bottom: 8.0,
              ),
              child: Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: widget.onClose, // Nút để đóng overlay
                  ),
                  Expanded(
                    child: TextField(
                      controller: _searchController,
                      focusNode: _focusNode,
                      decoration: InputDecoration(
                        hintText: 'Tìm người dùng bằng email...',
                        border: InputBorder.none, // Giao diện gọn gàng
                        suffixIcon: searchProvider.userQuery.isNotEmpty
                            ? IconButton(
                          icon: const Icon(Icons.clear, size: 20),
                          onPressed: () {
                            _searchController.clear();
                            // Gọi provider để xóa kết quả
                            context.read<SearchProvider>().clearUserSearch();
                            _focusNode.requestFocus(); // Giữ focus
                          },
                        )
                            : null,
                      ),
                      onChanged: (value) {
                        // Gọi provider để tìm kiếm
                        context.read<SearchProvider>().searchUsers(value);
                      },
                      textInputAction: TextInputAction.search,
                    ),
                  ),
                ],
              ),
            ),
            // Khu vực hiển thị kết quả
            Expanded(
              child: Container(
                color: theme.scaffoldBackgroundColor.withOpacity(0.98),
                child: _buildSearchResultsList(searchProvider),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Widget con để xây dựng danh sách kết quả
  Widget _buildSearchResultsList(SearchProvider searchProvider) {
    // Hiển thị loading
    if (searchProvider.isSearchingUsers) {
      return const Center(child: CircularProgressIndicator());
    }
    // Hiển thị không có kết quả
    if (searchProvider.userResults.isEmpty && searchProvider.userQuery.isNotEmpty) {
      return const Center(child: Text('Không tìm thấy người dùng nào.'));
    }
    // Hiển thị khi chưa nhập gì
    if (searchProvider.userQuery.isEmpty) {
      return const Center(child: Text('Nhập email để tìm kiếm.'));
    }

    // Hiển thị danh sách kết quả
    return ListView.builder(
      itemCount: searchProvider.userResults.length,
      itemBuilder: (context, index) {
        final user = searchProvider.userResults[index];
        return ListTile(
          leading: CircleAvatar(
            backgroundImage: (user.avatarUrl != null && user.avatarUrl!.isNotEmpty)
                ? NetworkImage(user.avatarUrl!) : null,
            child: (user.avatarUrl == null || user.avatarUrl!.isEmpty)
                ? const Icon(Icons.person) : null,
          ),
          title: Text(user.username),
          subtitle: Text(user.email),
          // Gọi hàm xử lý chung khi nhấn vào
          onTap: () => _handleUserTap(user),
        );
      },
    );
  }
}

