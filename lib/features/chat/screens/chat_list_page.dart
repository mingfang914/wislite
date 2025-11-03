import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/chat_room_model.dart';
import 'package:wislite/features/chat/providers/chat_provider.dart';
import 'package:wislite/features/chat/screens/chat_detail_page.dart';
import 'package:wislite/features/chat/widgets/chat_list_item.dart';
import 'package:wislite/features/search/widgets/user_search_overlay.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/features/post/widgets/user_info_header.dart';

class ChatPage extends StatefulWidget {
  const ChatPage({super.key});
  @override
  State<ChatPage> createState() => _ChatPageState();
}

class _ChatPageState extends State<ChatPage> {
  bool _isSearchOverlayVisible = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const UserInfoHeader(),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            tooltip: 'Tìm người dùng',
            onPressed: () {
              setState(() => _isSearchOverlayVisible = true);
            },
          ),
          IconButton(
            icon: const Icon(Icons.group_add),
            tooltip: 'Tạo nhóm mới',
            onPressed: () {
            },
          ),
        ],
      ),
      body: Stack(
        children: [
          // Lắng nghe ChatProvider
          Consumer<ChatProvider>(
            builder: (context, provider, child) {
              // Hiển thị loading nếu bất kỳ phần nào đang tải
              if (provider.isLoading || provider.isLoadingFriends) {
                return const Center(child: CircularProgressIndicator());
              }

              return RefreshIndicator( // Thêm RefreshIndicator
                onRefresh: () async {
                  // Gọi lại hàm tải dữ liệu trong provider
                  await context.read<ChatProvider>().loadDataForUser();
                },
                child: CustomScrollView(
                  slivers: [
                    const SliverToBoxAdapter(child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Text('Bắt đầu trò chuyện', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    )),
                    _buildFriendsToChatList(provider), // Truyền provider
                    const SliverToBoxAdapter(child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
                      child: Text('Trò chuyện gần đây', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    )),
                    _buildChatRoomsList(provider),
                  ],
                ),
              );
            },
          ),
          if (_isSearchOverlayVisible)
            UserSearchOverlay(
              searchContext: SearchContext.chat,
              onClose: () { setState(() => _isSearchOverlayVisible = false); },
            ),
        ],
      ),
    );
  }

  // Widget hiển thị danh sách bạn bè có thể chat
  Widget _buildFriendsToChatList(ChatProvider provider) {
    if (provider.isLoadingFriends) {
      return const SliverToBoxAdapter(child: Center(child: CircularProgressIndicator()));
    }
    if (provider.friendsList.isEmpty) {
      return const SliverToBoxAdapter(child: SizedBox.shrink());
    }

    return SliverToBoxAdapter(
      child: SizedBox(
        height: 100,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          itemCount: provider.friendsList.length,
          itemBuilder: (context, index) {
            final friend = provider.friendsList[index];
            return GestureDetector(
              onTap: () async {
                final chatId = await provider.startChatWithFriend(friend.uid);
                // Tạo ChatRoomModel tạm thời hoặc lấy lại
                final tempChatRoom = ChatRoomModel(
                  chatId: chatId, isGroup: false,
                  members: [FirebaseAuth.instance.currentUser!.uid, friend.uid]..sort(),
                  lastMessage: '', updatedAt: Timestamp.now(),
                );
                if (mounted) { // Kiểm tra mounted trước khi điều hướng
                  Navigator.push(context, MaterialPageRoute(builder: (_) =>
                      ChatDetailPage(chatId: chatId, chatRoom: tempChatRoom)
                  ));
                }
              },
              child: Container(
                width: 80,
                margin: const EdgeInsets.symmetric(horizontal: 8),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundImage: (friend.avatarUrl != null && friend.avatarUrl!.isNotEmpty)
                          ? NetworkImage(friend.avatarUrl!) : null,
                      child: (friend.avatarUrl == null || friend.avatarUrl!.isEmpty)
                          ? const Icon(Icons.person) : null,
                    ),
                    const SizedBox(height: 8),
                    Text(friend.username, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  // Widget hiển thị danh sách các cuộc trò chuyện hiện có
  Widget _buildChatRoomsList(ChatProvider provider) {
    // Không dùng StreamBuilder nữa
    if (provider.chatRooms.isEmpty) {
      return const SliverToBoxAdapter(
        child: Center(
          heightFactor: 5,
          child: Text('Bạn chưa có cuộc trò chuyện nào.'),
        ),
      );
    }

    final chatRooms = provider.chatRooms;
    return SliverList(
      delegate: SliverChildBuilderDelegate(
            (context, index) {
          return ChatListItem(chatRoom: chatRooms[index]);
        },
        childCount: chatRooms.length,
      ),
    );
  }
}