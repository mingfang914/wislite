import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/features/friends/providers/friends_provider.dart';
import 'package:wislite/features/friends/widgets/friend_list_item.dart';
import 'package:wislite/features/search/widgets/user_search_overlay.dart';
import 'package:wislite/features/post/widgets/user_info_header.dart';


class FriendsPage extends StatefulWidget {
  const FriendsPage({super.key});
  @override
  State<FriendsPage> createState() => _FriendsPageState();
}

class _FriendsPageState extends State<FriendsPage> {
  bool _isSearchOverlayVisible = false;

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const UserInfoHeader(),
          actions: [
            IconButton(
              icon: const Icon(Icons.search),
              tooltip: 'Tìm bạn bè',
              onPressed: () {
                setState(() => _isSearchOverlayVisible = true);
              },
            ),
          ],
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Đề xuất'),
              Tab(text: 'Lời mời'),
              Tab(text: 'Bạn bè'),
            ],
          ),
        ),
        body: Stack(
          children: [
            Consumer<FriendsProvider>(
              builder: (context, provider, child) {
                // Hiển thị loading dựa trên cờ loading chung của provider
                if (provider.isLoading) {
                  return const Center(child: CircularProgressIndicator());
                }
                // Nếu không loading, hiển thị TabBarView
                return TabBarView(
                  children: [
                    // Truyền provider toàn cục xuống các hàm build tab
                    _buildSuggestionsTab(context, provider),
                    _buildRequestsTab(context, provider),
                    _buildFriendsListTab(context, provider),
                  ],
                );
              },
            ),

            // Overlay tìm kiếm giữ nguyên
            if (_isSearchOverlayVisible)
              UserSearchOverlay(
                searchContext: SearchContext.friends,
                onClose: () {
                  setState(() => _isSearchOverlayVisible = false);
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildSuggestionsTab(BuildContext context, FriendsProvider provider) {
    if (provider.suggestedUsers.isEmpty) {
      return const Center(child: Text('Không có gợi ý nào.'));
    }
    return RefreshIndicator(
      onRefresh: () => provider.loadInitialData(),
      child: ListView.builder(
        itemCount: provider.suggestedUsers.length,
        itemBuilder: (context, index) {
          return FriendListItem(
            user: provider.suggestedUsers[index],
            type: FriendListItemType.suggestion,
          );
        },
      ),
    );
  }

  Widget _buildRequestsTab(BuildContext context, FriendsProvider provider) {
    // Gộp cả hai danh sách lời mời
    final allRequests = [...provider.friendRequests, ...provider.sentRequests];

    if (allRequests.isEmpty) {
      return const Center(child: Text('Không có lời mời nào.'));
    }
    return RefreshIndicator(
      onRefresh: () => provider.loadInitialData(),
      child: ListView.builder(
        itemCount: allRequests.length,
        itemBuilder: (context, index) {
          final user = allRequests[index];
          // Xác định type dựa trên việc user có trong danh sách gốc nào
          final type = provider.friendRequests.any((u) => u.uid == user.uid)
              ? FriendListItemType.request // Lời mời nhận được
              : FriendListItemType.sentRequest; // Lời mời đã gửi

          return FriendListItem(
            user: user,
            type: type,
          );
        },
      ),
    );
  }

  Widget _buildFriendsListTab(BuildContext context, FriendsProvider provider) {
    if (provider.friendsList.isEmpty) {
      return const Center(child: Text('Bạn chưa có người bạn nào.'));
    }
    return RefreshIndicator(
      onRefresh: () => provider.loadInitialData(),
      child: ListView.builder(
        itemCount: provider.friendsList.length,
        itemBuilder: (context, index) {
          return FriendListItem(
            user: provider.friendsList[index],
            type: FriendListItemType.friend,
          );
        },
      ),
    );
  }
}

