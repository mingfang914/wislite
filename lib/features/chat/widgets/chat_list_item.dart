import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/chat_room_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/chat/screens/chat_detail_page.dart';
import 'package:wislite/features/chat/services/chat_service.dart';

class ChatListItem extends StatelessWidget {
  final ChatRoomModel chatRoom;

  const ChatListItem({super.key, required this.chatRoom});

  @override
  Widget build(BuildContext context) {
    Widget avatar;
    String title;
    final currentUserId = FirebaseAuth.instance.currentUser!.uid;
    final userDataProvider = context.watch<UserDataProvider>(); // Lắng nghe provider

    if (chatRoom.isGroup) {
      // --- LOGIC CHO CHAT NHÓM---
      title = chatRoom.chatName ?? 'Nhóm không tên';
      avatar = CircleAvatar(
        radius: 28, // Tăng kích thước avatar
        child: const Icon(Icons.group),
      );
    } else {
      // --- LOGIC CHO CHAT 1-1---
      final otherUserId = chatRoom.members.firstWhere((id) => id != currentUserId, orElse: () => '');

      if (otherUserId == ChatService.aiUserId) {
        title = chatRoom.chatName ?? 'Gemini AI'; // Lấy tên từ model
        avatar = const CircleAvatar(
          radius: 28,
          child: Icon(Icons.auto_awesome), // Icon AI
        );
      }
      else {
        // 1. Lấy thông tin người kia từ cache
        final UserModel? otherUser = userDataProvider.getUser(otherUserId);

        // 2. Nếu chưa có trong cache
        if (otherUser == null) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (context.mounted) { // Kiểm tra mounted
              // Chỗ này sẽ không còn gọi với 'gemini_ai_user_id' nữa
            }
          });
          // 4. Hiển thị loading tạm thời
          title = 'Đang tải...';
          avatar = const CircleAvatar(radius: 28, child: CircularProgressIndicator(strokeWidth: 2.0));
        } else {
          // 5. Nếu đã có, hiển thị thông tin
          title = otherUser.username;
          avatar = CircleAvatar(
            radius: 28,
            backgroundImage: (otherUser.avatarUrl != null && otherUser.avatarUrl!.isNotEmpty)
                ? NetworkImage(otherUser.avatarUrl!) : null,
            child: (otherUser.avatarUrl == null || otherUser.avatarUrl!.isEmpty)
                ? const Icon(Icons.person) : null,
          );
        }
      }
    }

    // --- PHẦN LISTTILE  ---
    return ListTile(
      leading: avatar,
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
      subtitle: Text(
        chatRoom.lastMessage,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      trailing: Text(
        TimeUtils.getTimeAgo(chatRoom.updatedAt),
        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
      ),
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ChatDetailPage(
              chatId: chatRoom.chatId,
              chatRoom: chatRoom,
            ),
          ),
        );
      },
    );
  }
}