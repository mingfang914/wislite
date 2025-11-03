import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/friends/providers/friends_provider.dart';
import 'package:wislite/features/friends/services/friends_service.dart';
import 'package:wislite/features/home/widgets/post_card.dart';
import 'package:wislite/features/profile/screens/edit_profile_page.dart';
import 'package:wislite/features/auth/services/auth_service.dart';


class ProfilePage extends StatefulWidget {
  final String userId;
  const ProfilePage({super.key, required this.userId});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final AuthService _authService = AuthService();
  final FriendsService _friendsService = FriendsService(); // Service để lấy stream status
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;

  @override
  void initState() {
    super.initState();
    // Yêu cầu tải dữ liệu profile khi trang được mở lần đầu
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        // Lấy UserDataProvider bằng context.read (an toàn trong initState/addPostFrameCallback)
        final userDataProvider = context.read<UserDataProvider>();
        userDataProvider.fetchUserIfNeeded(widget.userId);
        userDataProvider.fetchPostsIfNeeded(widget.userId);
      }
    });
  }

  int _calculateTotalReactions(List<Post>? posts) {
    if (posts == null || posts.isEmpty) return 0;
    return posts.fold(0, (sum, post) => sum + post.totalReactionCount);
  }

  @override
  Widget build(BuildContext context) {
    final bool isMyProfile = widget.userId == _currentUserId;
    final theme = Theme.of(context);

    final friendsProvider = context.read<FriendsProvider>();
    final userDataProvider = context.watch<UserDataProvider>();

    final UserModel? user = userDataProvider.getUser(widget.userId);
    final List<Post>? posts = userDataProvider.getPosts(widget.userId);
    final int? friendCount = userDataProvider.getFriendCount(widget.userId);
    final bool isLoadingUser = userDataProvider.isLoadingUser(widget.userId);
    final int totalReactions = _calculateTotalReactions(posts);

    return Scaffold(
      body: RefreshIndicator(
        // Gọi hàm refresh của UserDataProvider
        onRefresh: () => userDataProvider.refreshProfileData(widget.userId),
        child: CustomScrollView(
          slivers: <Widget>[
            SliverAppBar(
              expandedHeight: 250.0, // Chiều cao tối đa của header
              floating: false,
              pinned: true, // Giữ AppBar nhỏ lại khi cuộn lên
              snap: false,
              elevation: 1,
              backgroundColor: theme.cardColor, // Màu nền AppBar khi co lại
              flexibleSpace: FlexibleSpaceBar(
                background: _buildHeaderBackground(user), // Ảnh bìa và Avatar
              ),

            ),
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(top: 60.0, left: 16.0, right: 16.0, bottom: 16.0), // Tăng top padding để không bị che bởi avatar
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Tên người dùng
                    if (user != null)
                      Text(
                        user.username,
                        style: theme.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.bold),
                      )
                    else if (isLoadingUser)
                      const Text("Đang tải...", style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),

                    // Descripton
                    if (user?.description != null && user!.description!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Text(user.description!, style: theme.textTheme.bodyMedium),
                      ),

                    //Location - vị tri
                    if (user?.locationName != null && user!.locationName!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8.0),
                        child: Row(
                          children: [
                            Icon(Icons.location_on_outlined, size: 16, color: theme.textTheme.bodySmall?.color),
                            const SizedBox(width: 4),
                            Expanded(child:
                              Text(
                                user.locationName!,
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          ],
                        ),
                      ),

                    const SizedBox(height: 16),
                    // Nút Hành động (Edit/Friend Status)
                    _buildActionButton(context, isMyProfile, widget.userId, friendsProvider, userDataProvider), // Truyền provider vào
                    const SizedBox(height: 24),

                    // Stats (Thống kê)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildStatColumn('Bài viết', posts?.length ?? 0),
                        _buildStatColumn('Bạn bè', friendCount ?? 0),
                        _buildStatColumn('Cảm xúc', totalReactions),                      ],
                    ),
                    const Divider(height: 32),
                    const Text('Bài viết', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                  ],
                ),
              ),
            ),
            _buildPostsList(posts, isLoadingUser),
          ],
        ),
      ),
    );
  }

  /// Widget xây dựng phần nền của Header (Ảnh bìa, Avatar)
  Widget _buildHeaderBackground(UserModel? user) {
    return Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none, // Cho phép avatar tràn ra ngoài
      children: [
        // Ảnh bìa mặc định từ assets
        Image.asset(
          'assets/default_cover.png',
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            // Fallback nếu ảnh asset bị lỗi
            return Container(color: Colors.grey[300], child: const Icon(Icons.image_not_supported));
          },
        ),
        // Lớp phủ mờ nhẹ (tùy chọn)
        Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [Colors.black.withOpacity(0.3), Colors.transparent],
              begin: Alignment.bottomCenter,
              end: Alignment.center,
            ),
          ),
        ),
        // Avatar ở giữa, hơi dịch xuống dưới
        Positioned(
          bottom: 30,
          right: 0,
          child: Center(
            child: CircleAvatar(
              radius: 54,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor, // Viền trắng
              child: CircleAvatar(
                radius: 50,
                backgroundImage: (user?.avatarUrl != null && user!.avatarUrl!.isNotEmpty)
                    ? NetworkImage(user.avatarUrl!) : null,
                child: (user?.avatarUrl == null || user!.avatarUrl!.isEmpty)
                    ? const Icon(Icons.person, size: 50) : null,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Widget xây dựng nút hành động chính (Edit/Add Friend/Friends)
  Widget _buildActionButton(
      BuildContext context,
      bool isMyProfile,
      String profileUserId,
      FriendsProvider friendsProvider,
      UserDataProvider userDataProvider,
      ) {
    if (isMyProfile) {
      return SizedBox(
        width: double.infinity,
        child: OutlinedButton.icon(
          icon: const Icon(Icons.edit, size: 18),
          label: const Text('Chỉnh sửa trang cá nhân'),
          onPressed: () {
            // final user = context.read<UserDataProvider>().getUser(profileUserId); // Dùng provider đã truyền vào
            final user = userDataProvider.getUser(profileUserId);
            if (user != null) {
              Navigator.push(context, MaterialPageRoute(
                builder: (_) => EditProfilePage(currentUser: user),
              ));
            }
          },
          style: OutlinedButton.styleFrom(
            padding: const EdgeInsets.symmetric(vertical: 12),
            side: BorderSide(color: Theme.of(context).dividerColor),
          ),
        ),
      );
    } else {
      // Dùng StreamBuilder để hiển thị nút dựa trên trạng thái bạn bè
      return StreamBuilder<String>(
        stream: _friendsService.getFriendshipStatusStream(profileUserId),
        builder: (streamContext, snapshot) { // Đổi tên context
          final status = snapshot.data ?? 'loading';
          // Lấy userModel từ UserDataProvider đã truyền vào
          final userModel = userDataProvider.getUser(profileUserId);

          switch (status) {
            case 'loading':
              return SizedBox(width: double.infinity, child: ElevatedButton.icon(onPressed: null, icon: const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)), label: const Text('Đang tải...'), style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12))));
            case 'not_friends':
              return SizedBox(width: double.infinity, child: ElevatedButton.icon(
                icon: const Icon(Icons.person_add, size: 18), label: const Text('Thêm bạn bè'),
                onPressed: userModel != null ? () => friendsProvider.sendRequest(userModel) : null,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
              ));
            case 'pending_sent':
              return SizedBox(width: double.infinity, child: OutlinedButton.icon(
                icon: const Icon(Icons.cancel_schedule_send, size: 18), label: const Text('Hủy lời mời'),
                onPressed: userModel != null ? () => friendsProvider.cancelRequest(userModel) : null,
                style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
              ));
            case 'pending_received':
              return SizedBox(width: double.infinity, child: ElevatedButton.icon(
                icon: const Icon(Icons.check, size: 18), label: const Text('Phản hồi lời mời'),
                onPressed: userModel != null ? () => friendsProvider.acceptRequest(userModel) : null,
                style: ElevatedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
              ));
            case 'accepted':
              return Row(
                children: [
                  Expanded(child: OutlinedButton.icon(icon: const Icon(Icons.check, size: 18, color: Colors.green), label: const Text('Bạn bè'), onPressed: () { /* Menu options */ }, style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)))),
                  const SizedBox(width: 8),
                  Tooltip(
                    message: 'Hủy kết bạn',
                    child: IconButton(
                      icon: Icon(Icons.person_remove_alt_1_outlined, color: Colors.red[700]),
                      onPressed: userModel != null ? () => friendsProvider.removeFriend(userModel) : null,
                      style: IconButton.styleFrom(side: BorderSide(color: Theme.of(context).dividerColor), padding: const EdgeInsets.all(12)),
                    ),
                  ),
                ],
              );
            default: return const SizedBox.shrink();
          }
        },
      );
    }
  }

  /// Widget con cho cột thống kê
  Widget _buildStatColumn(String label, int count) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(count.toString(), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
      ],
    );
  }

  /// Widget xây dựng danh sách bài viết
  Widget _buildPostsList(List<Post>? posts, bool isLoadingUser) {
    if (isLoadingUser && posts == null) {
      return const SliverFillRemaining(child: Center(child: CircularProgressIndicator()));
    }
    if (posts == null || posts.isEmpty) {
      return const SliverFillRemaining(child: Center(child: Text('Chưa có bài viết nào.')));
    }
    return SliverList(
      delegate: SliverChildBuilderDelegate(
            (context, index) {
          return PostCard(post: posts[index]);
        },
        childCount: posts.length,
      ),
    );
  }
}

