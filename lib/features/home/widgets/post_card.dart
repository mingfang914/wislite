import 'package:cached_network_image/cached_network_image.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/home/services/post_service.dart';
import 'package:wislite/features/post/screens/edit_post_page.dart';
import 'package:wislite/features/post/screens/post_detail_page.dart';
import 'package:wislite/features/profile/screens/profile_page.dart';
import 'package:wislite/features/search/providers/search_provider.dart';
import 'package:wislite/features/search/screens/post_search_page.dart';
import 'package:wislite/common/utils/location_utils.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:wislite/features/chat/providers/chat_provider.dart';
import 'package:wislite/features/chat/services/chat_service.dart';
import 'package:wislite/common/models/chat_room_model.dart';

class PostCard extends StatefulWidget {
  final Post post;
  final bool isDetailPage;

  const PostCard({
    super.key,
    required this.post,
    this.isDetailPage = false,
  });

  @override
  State<PostCard> createState() => _PostCardState();
}

class _PostCardState extends State<PostCard> {
  final PostService _postService = PostService();
  final String? _currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final ChatService _chatService = ChatService();
  String? _myReaction;
  late Map<String, int> _reactionCounts;
  late int _totalReactionCount;

  bool _isLiked = false;
  late int _likeCount;
  Future<String>? _locationFuture;

  @override
  void initState() {
    super.initState();
    _reactionCounts = Map<String, int>.from(widget.post.reactionCounts);
    _totalReactionCount = widget.post.totalReactionCount;
    if (_currentUserId != null) {
      _checkReactionStatus();
    }
    if (widget.post.location != null) {
      _locationFuture = LocationUtils.getAddressFromGeoPoint(widget.post.location!);
    }
  }

  void _checkReactionStatus() async {
    if (_currentUserId == null) return;
    String? reaction = await _postService.getCurrentUserReaction(
      widget.post.postId,
      _currentUserId!,
    );
    if (mounted) {
      setState(() {
        _myReaction = reaction;
        // Tải lại counts từ server để đồng bộ
        _reactionCounts = Map<String, int>.from(widget.post.reactionCounts);
        _totalReactionCount = widget.post.totalReactionCount;
      });
    }
  }

  void _handleReaction(String reactionType) async {
    if (_currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content: Text('Vui lòng đăng nhập để thả cảm xúc.'),
        backgroundColor: Colors.orange,
      ));
      return;
    }

    // Lưu lại trạng thái cũ để rollback nếu lỗi
    final String? oldReaction = _myReaction;
    final Map<String, int> oldCounts = Map<String, int>.from(_reactionCounts);
    final int oldTotalCount = _totalReactionCount;

    String? newReaction;
    if (_myReaction == reactionType) {
      newReaction = null;
    } else {
      newReaction = reactionType;
    }

    // Cập nhật UI ngay lập tức (Optimistic Update)
    setState(() {
      _myReaction = newReaction;

      // Cập nhật tổng số
      if (oldReaction != null && newReaction == null) {
        _totalReactionCount--; // Gỡ bỏ
      } else if (oldReaction == null && newReaction != null) {
        _totalReactionCount++; // Chọn mới
      }

      // Cập nhật map đếm chi tiết
      if (oldReaction != null) {
        _reactionCounts[oldReaction] = (_reactionCounts[oldReaction] ?? 1) - 1;
      }
      if (newReaction != null) {
        _reactionCounts[newReaction] = (_reactionCounts[newReaction] ?? 0) + 1;
      }
    });

    try {
      // Gọi service
      await _postService.setReaction(
        widget.post.postId,
        _currentUserId!,
        newReaction,
      );
    } catch (e) {
      print("Lỗi khi set reaction: $e");
      // Rollback (khôi phục) UI nếu có lỗi
      if (mounted) {
        setState(() {
          _myReaction = oldReaction;
          _reactionCounts = oldCounts;
          _totalReactionCount = oldTotalCount;
        });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Không thể cập nhật cảm xúc: $e'),
          backgroundColor: Colors.red,
        ));
      }
    }
  }

  /// Hiển thị menu chọn reaction (Dùng BottomSheet đơn giản)
  void _showReactionMenu() {
    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return SafeArea(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                // Bạn có thể thay thế Text bằng Icon hoặc hình ảnh
                _buildReactionIcon('like', Icons.thumb_up),
                _buildReactionIcon('love', Icons.favorite),
                _buildReactionIcon('haha', Icons.sentiment_satisfied_alt),
                _buildReactionIcon('wow', Icons.sentiment_very_satisfied),
                _buildReactionIcon('sad', Icons.sentiment_dissatisfied),
                _buildReactionIcon('angry', Icons.sentiment_very_dissatisfied),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Widget con cho icon trong menu
  Widget _buildReactionIcon(String reactionType, IconData icon) {
    return IconButton(
      iconSize: 32,
      icon: Icon(icon, color: _getReactionColor(reactionType)),
      onPressed: () {
        Navigator.of(context).pop(); // Đóng sheet
        _handleReaction(reactionType); // Gửi reaction
      },
    );
  }

  /// Helper để lấy màu cho reaction (tùy chọn)
  IconData _getReactionIcon(String? reactionType) {
    switch (reactionType) {
      case 'like':
        return Icons.thumb_up;
      case 'love':
        return Icons.favorite;
      case 'haha':
        return Icons.sentiment_satisfied_alt;
      case 'wow':
        return Icons.sentiment_very_satisfied;
      case 'sad':
        return Icons.sentiment_dissatisfied;
      case 'angry':
        return Icons.sentiment_very_dissatisfied;
      default:
        return Icons.thumb_up_outlined; // Icon default khi chưa chọn
    }
  }

  String _getReactionText(String? reactionType) {
    switch (reactionType) {
      case 'like':
        return 'Thích';
      case 'love':
        return 'Yêu thích';
      case 'haha':
        return 'Haha';
      case 'wow':
        return 'Wow';
      case 'sad':
        return 'Buồn';
      case 'angry':
        return 'Phẫn nộ';
      default:
        return 'Thích'; // Chữ default
    }
  }

  Color _getReactionColor(String? reactionType) {
    // Màu khi đã chọn
    switch (reactionType) {
      case 'love':
        return Colors.pink;
      case 'haha':
      case 'wow':
        return Colors.amber;
      case 'sad':
        return Colors.deepPurple;
      case 'angry':
        return Colors.red;
      case 'like':
        return Theme.of(context).primaryColor;
      default:
      // Màu default khi chưa chọn
        return Colors.grey[700]!;
    }
  }

  /// Xử lý khi chọn một mục từ menu "..."
  void _handleMenuSelection(String value, String offenderUsername) {
    switch (value) {
      case 'edit':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => EditPostPage(postToEdit: widget.post)),
        );
        break;
      case 'delete':
        _showDeleteConfirmation();
        break;
      case 'report':
        _showReportDialog(offenderUsername);
        break;
    }
  }

  void _showDeleteConfirmation() {
    if (widget.post.userId != _currentUserId) return;
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc muốn xóa bài viết này? Hành động này không thể hoàn tác.'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Hủy')),
          TextButton(
            onPressed: () async {
              Navigator.of(ctx).pop();
              try {
                await _postService.deletePost(widget.post.postId);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đã xóa bài viết.'), backgroundColor: Colors.green),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Xóa bài viết thất bại: $e'), backgroundColor: Colors.red),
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

  /// Hiển thị dialog báo cáo bài viết
  void _showReportDialog(String offenderUsername) async {
    final UserModel? reporter = context.read<UserDataProvider>().currentUserModel;
    if (reporter == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể gửi báo cáo: Lỗi thông tin người dùng.'), backgroundColor: Colors.red),
      );
      return;
    }

    final List<String> reasonPrefixes = [
      'Spam hoặc lừa đảo',
      'Nội dung 18+',
      'Ngôn từ kích động',
      'Thông tin sai lệch',
      'Quấy rối hoặc Bắt nạt',
      'Vấn đề khác',
    ];

    // 2. Await kết quả (String?) trả về từ dialog
    final String? finalReason = await showDialog<String?>(
      context: context,
      barrierDismissible: true,
      builder: (ctx) {
        // Gọi widget dialog mới (đã rút gọn)
        return _ReportDialogWidget(
          reasonPrefixes: reasonPrefixes,
        );
      },
    );

    if (finalReason != null) {
      // Nếu người dùng nhấn "Gửi" (không phải "Hủy")
      try {
        await _postService.reportPost(
          post: widget.post,
          reporter: reporter,
          offenderUsername: offenderUsername,
          reason: finalReason,
        );

        // 'mounted' này là của _PostCardState (an toàn)
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Cảm ơn bạn đã báo cáo.'), backgroundColor: Colors.green),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gửi báo cáo thất bại: $e'), backgroundColor: Colors.red),
          );
        }
      }
    }
  }

  ///Giữ lại để chia sẻ ra bên ngoài
  void _sharePostExternally() {
    String shareContent = widget.post.content;
    if (widget.post.imageUrl != null && widget.post.imageUrl!.isNotEmpty) {
      shareContent += "\n\n${widget.post.imageUrl!}";
    }
    Share.share(shareContent, subject: 'Bài viết từ WisLite');
  }

  ///  Hiển thị Bottom Sheet với các tùy chọn chia sẻ
  void _showShareOptions(BuildContext context) {
    // Lấy ChatProvider, nhưng không "watch" (lắng nghe)
    final chatProvider = context.read<ChatProvider>();
    final allChatRooms = chatProvider.chatRooms;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Cho phép sheet cao hơn
      builder: (ctx) {
        return ConstrainedBox(
          // Giới hạn chiều cao tối đa là 60% màn hình
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Tùy chọn chia sẻ ra bên ngoài
              ListTile(
                leading: const Icon(Icons.public),
                title: const Text('Chia sẻ ra bên ngoài...'),
                onTap: () {
                  Navigator.of(ctx).pop(); // Đóng sheet
                  _sharePostExternally(); // Gọi hàm cũ
                },
              ),
              const Divider(height: 1),

              // 2. Tiêu đề "Chia sẻ trong Wis"
              const Padding(
                padding: EdgeInsets.all(16.0),
                child: Text(
                  'Chia sẻ trong Wis',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
              ),

              // 3. Danh sách các phòng chat
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: allChatRooms.length,
                  itemBuilder: (context, index) {
                    final chatRoom = allChatRooms[index];
                    // Chúng ta cần một widget con để xử lý việc lấy
                    // thông tin user (giống như ChatListItem)
                    return _ShareChatListItem(
                      chatRoom: chatRoom,
                      currentUserId: _currentUserId ?? "",
                      onTap: () {
                        // Khi nhấn vào, đóng sheet và xử lý
                        Navigator.of(ctx).pop();
                        _handleSendToChat(chatRoom);
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Xử lý logic khi gửi
  void _handleSendToChat(ChatRoomModel chatRoom) async {
    try {
      // Kiểm tra xem có phải là AI Chat không
      final bool isAiChat = chatRoom.chatId.startsWith(ChatService.aiChatPrefix);

      if (isAiChat) {
        // Gửi đến AI với prompt tùy chỉnh
        await _chatService.sendPostToAi(
          aiChatId: chatRoom.chatId,
          postContent: widget.post.content,
          postImageUrl: widget.post.imageUrl,
        );
      } else {
        // Gửi đến bạn bè
        await _chatService.sendPostAsMessage(
          chatId: chatRoom.chatId,
          postContent: widget.post.content,
          postImageUrl: widget.post.imageUrl,
        );
      }

      // Thông báo thành công
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Đã chia sẻ bài viết đến ${chatRoom.chatName ?? "cuộc trò chuyện"}.'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      // Thông báo lỗi
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Lỗi khi chia sẻ: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _sharePost() {
    String shareContent = widget.post.content;
    if (widget.post.imageUrl != null && widget.post.imageUrl!.isNotEmpty) {
      shareContent += "\n\n${widget.post.imageUrl!}";
    }
    Share.share(shareContent, subject: 'Bài viết từ WisLite');
  }


  @override
  Widget build(BuildContext context) {
    final bool isMyPost = widget.post.userId == _currentUserId;

    return Card(
      margin: widget.isDetailPage
          ? const EdgeInsets.only(bottom: 8.0)
          : const EdgeInsets.symmetric(vertical: 8.0, horizontal: 8.0),
      elevation: widget.isDetailPage ? 0 : 2,
      shape: widget.isDetailPage
          ? const RoundedRectangleBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildPostHeader(isMyPost),
          if (widget.post.location != null)
            _buildLocationDisplay(),
          InkWell(
            onTap: widget.isDetailPage
                ? null
                : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostDetailPage(post: widget.post))),
            child: Container(
              decoration: BoxDecoration(
                border: Border(
                  top: BorderSide(
                    color: Colors.grey,   // Màu border top
                    width: 1.0,          // Độ dày border top
                  ),
                  bottom: BorderSide(
                    color: Colors.grey,   // Màu border bottom
                    width: 1.0,          // Độ dày border bottom
                  ),
                  // Bỏ qua left và right, chúng mặc định là none
                ),
              ),
              margin: EdgeInsets.all(10.0),
              padding: const EdgeInsets.symmetric(horizontal: 10.0, vertical: 8.0),
              child: Text(widget.post.content, style: const TextStyle(fontSize: 15)),
            ),
          ),
          if (widget.post.hashtag != null && widget.post.hashtag!.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16.0, 0, 16.0, 8.0),
              child: Wrap(
                spacing: 8.0, runSpacing: 4.0,
                children: widget.post.hashtag!.map((hashtag) {
                  return InkWell(
                    onTap: () {
                      final searchProvider = context.read<SearchProvider>();
                      searchProvider.setPostSearchType(SearchType.hashtag);
                      searchProvider.searchPosts(hashtag.substring(1));
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PostSearchPage()),
                      );
                    },
                    child: Text(hashtag, style: const TextStyle(color: Colors.blue, fontWeight: FontWeight.w500)),
                  );
                }).toList(),
              ),
            ),
          if (widget.post.imageUrl != null && widget.post.imageUrl!.isNotEmpty)
            InkWell(
              onTap: widget.isDetailPage
                  ? null
                  : () => Navigator.push(context, MaterialPageRoute(builder: (_) => PostDetailPage(post: widget.post))),
              child: CachedNetworkImage(
                imageUrl: widget.post.imageUrl!,
                fit: BoxFit.cover,
                width: double.infinity,
                placeholder: (context, url) => Container(height: 250, color: Colors.grey[200], child: const Center(child: CircularProgressIndicator())),
                errorWidget: (context, url, error) => Container(height: 250, color: Colors.grey[200], child: const Icon(Icons.error, color: Colors.red)),
              ),
            ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 4.0),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildLikeButton(),
                if (!widget.isDetailPage)
                  _buildCommentButton(context),
                _buildShareButton(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Xây dựng header của bài đăng (Avatar, Tên, Time, Location, Menu)
  Widget _buildPostHeader(bool isMyPost) {
    return Consumer<UserDataProvider>(
      builder: (context, userDataProvider, child) {
        final userData = userDataProvider.getUser(widget.post.userId);
        final isLoading = userDataProvider.isLoadingUser(widget.post.userId);

        // Trường hợp 1: Chưa có data VÀ không đang tải -> Yêu cầu tải
        if (userData == null && !isLoading) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if(mounted && !userDataProvider.isLoadingUser(widget.post.userId)) {
              context.read<UserDataProvider>().fetchUserIfNeeded(widget.post.userId);
            }
          });
          // Hiển thị loading tạm thời
          return _buildHeaderContent(null, "Đang tải...", isMyPost);
        }
        // Trường hợp 2: Chưa có data VÀ đang tải -> Hiển thị loading
        else if (userData == null && isLoading) {
          return _buildHeaderContent(null, "Đang tải...", isMyPost);
        }
        // Trường hợp 3: Đã có data
        else if (userData != null) {
          return _buildHeaderContent(userData.avatarUrl, userData.username, isMyPost);
        }
        // Trường hợp 4: Lỗi (hiếm)
        else {
          return _buildHeaderContent(null, "Người dùng lỗi", isMyPost);
        }
      },
    );
  }

  Widget _buildLocationDisplay() {
    // _locationFuture đã được khởi tạo trong initState
    if (_locationFuture == null) return const SizedBox.shrink();

    return FutureBuilder<String>(
      future: _locationFuture,
      builder: (context, locSnapshot) {
        // Chỉ hiển thị khi có dữ liệu và không phải là "Không rõ vị trí"
        if (locSnapshot.hasData && locSnapshot.data != "Không rõ vị trí" && locSnapshot.data != "Vị trí không hợp lệ") {
          return Padding(
            // Đặt padding cho widget vị trí
            padding: const EdgeInsets.fromLTRB(16.0, 4.0, 16.0, 0.0),
            child: Row(
              children: [
                Icon(Icons.location_on_outlined, size: 14, color: Colors.grey[600]),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    locSnapshot.data!,
                    style: TextStyle(fontSize: 13, color: Colors.grey[700], fontStyle: FontStyle.italic),
                    overflow: TextOverflow.ellipsis,
                    maxLines: 2, // Cho phép hiển thị tối đa 2 dòng
                  ),
                ),
              ],
            ),
          );
        }
        // Không hiển thị gì nếu đang tải hoặc không có dữ liệu
        return const SizedBox.shrink();
      },
    );
  }

  /// Nội dung chi tiết của header
  Widget _buildHeaderContent(String? avatarUrl, String username, bool isMyPost) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12.0, 12.0, 4.0, 4.0),
      child: Row(
        children: [
          GestureDetector(
            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(userId: widget.post.userId))),
            child: CircleAvatar(
              radius: 20,
              // --- THAY ĐỔI: Hiển thị loading nếu username đang tải ---
              backgroundColor: (username == "Đang tải...") ? Colors.grey[200] : null,
              backgroundImage: (avatarUrl != null && avatarUrl.isNotEmpty) ? NetworkImage(avatarUrl) : null,
              child: (avatarUrl == null || avatarUrl.isEmpty) && (username != "Đang tải...")
                  ? const Icon(Icons.person, size: 20)
                  : (username == "Đang tải...")
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : null,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GestureDetector(
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => ProfilePage(userId: widget.post.userId))),
                  child: Text(username, style: const TextStyle(fontWeight: FontWeight.bold)),
                ),
                Row(
                  children: [
                    Text(TimeUtils.getTimeAgo(widget.post.createdAt), style: Theme.of(context).textTheme.bodySmall),
                    if (widget.post.editedAt != null)
                      Tooltip(
                        message: 'Đã chỉnh sửa lúc: ${TimeUtils.formatMessageTimestamp(widget.post.editedAt!)}',
                        child: Padding(
                          padding: const EdgeInsets.only(left: 6.0),
                          child: Text('• Đã chỉnh sửa', style: TextStyle(fontSize: 11, color: Colors.grey[500], fontStyle: FontStyle.italic)),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          PopupMenuButton<String>(
            onSelected: (value) => _handleMenuSelection(value, username),
            icon: Icon(Icons.more_horiz, color: Colors.grey[600]),
            tooltip: 'Tùy chọn',
            itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
              if (isMyPost) ...[
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: ListTile(leading: Icon(Icons.edit_outlined, size: 20), title: Text('Chỉnh sửa bài viết', style: TextStyle(fontSize: 14))),
                  height: 40,
                ),
                const PopupMenuItem<String>(
                  value: 'delete',
                  child: ListTile(leading: Icon(Icons.delete_outline, size: 20, color: Colors.red), title: Text('Xóa bài viết', style: TextStyle(fontSize: 14, color: Colors.red))),
                  height: 40,
                ),
              ] else ...[
                const PopupMenuItem<String>(
                  value: 'report',
                  child: ListTile(leading: Icon(Icons.flag_outlined, size: 20, color: Colors.orange), title: Text('Báo cáo bài viết', style: TextStyle(fontSize: 14, color: Colors.orange))),
                  height: 40,
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }


  Widget _buildLikeButton() {
    final IconData icon = _getReactionIcon(_myReaction);
    final String label = _getReactionText(_myReaction);
    final Color color = _getReactionColor(_myReaction);
    final bool isReacted = _myReaction != null;

    return TextButton.icon(
      onPressed: () {
        _handleReaction(_myReaction ?? 'like');
      },
      onLongPress: _showReactionMenu,
      icon: Icon(
        icon,
        size: 20,
        color: color, // Màu động
      ),
      label: Text(
        // Hiển thị tổng số cảm xúc
        '${isReacted ? label : 'Thích'} ${_totalReactionCount > 0 ? _totalReactionCount : ''}',
        style: TextStyle(
          color: color, // Màu động
          fontWeight: isReacted ? FontWeight.bold : FontWeight.normal,
        ),
      ),
      style: TextButton.styleFrom(
        foregroundColor: color,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }

  Widget _buildCommentButton(BuildContext context) {
    return TextButton.icon(
      onPressed: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => PostDetailPage(post: widget.post)),
        );
      },
      icon: Icon(Icons.chat_bubble_outline, size: 20, color: Colors.grey[700]),
      label: Text(
        'Bình luận ${widget.post.commentCount > 0 ? widget.post.commentCount : ''}',
        style: TextStyle(color: Colors.grey[700]),
      ),
      style: TextButton.styleFrom(
        foregroundColor: Colors.grey[700],
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }

  Widget _buildShareButton() {
    return TextButton.icon(
      onPressed: () => _showShareOptions(context), // <-- THÊM DÒNG NÀY
      icon: Icon(Icons.share_outlined, size: 20, color: Colors.grey[700]),
      label: Text('Chia sẻ', style: TextStyle(color: Colors.grey[700])),
      style: TextButton.styleFrom(
        foregroundColor: Colors.grey[700],
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      ),
    );
  }
}

/// Widget con để hiển thị một mục chat trong bottom sheet
class _ShareChatListItem extends StatelessWidget {
  final ChatRoomModel chatRoom;
  final String currentUserId;
  final VoidCallback onTap;

  const _ShareChatListItem({
    required this.chatRoom,
    required this.currentUserId,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget avatar;
    String title;

    // Lắng nghe UserDataProvider
    final userDataProvider = context.watch<UserDataProvider>();

    if (chatRoom.isGroup) {
      // --- LOGIC CHO CHAT NHÓM ---
      title = chatRoom.chatName ?? 'Nhóm không tên';
      avatar = const CircleAvatar(child: Icon(Icons.group));
    } else if (chatRoom.chatId.startsWith(ChatService.aiChatPrefix)) {
      // --- LOGIC CHO CHAT AI ---
      title = chatRoom.chatName ?? 'Gemini AI';
      avatar = const CircleAvatar(child: Icon(Icons.auto_awesome));
    } else {
      // --- LOGIC CHO CHAT 1-1 (BẠN BÈ) ---
      final otherUserId = chatRoom.members.firstWhere((id) => id != currentUserId, orElse: () => '');

      final UserModel? otherUser = userDataProvider.getUser(otherUserId);

      if (otherUser == null) {
        // Yêu cầu tải nếu chưa có (không nên xảy ra nếu ChatPage đã tải)
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            context.read<UserDataProvider>().fetchUserIfNeeded(otherUserId);
          }
        });
        title = 'Đang tải...';
        avatar = const CircleAvatar(child: CircularProgressIndicator(strokeWidth: 2));
      } else {
        // Hiển thị thông tin bạn bè
        title = otherUser.username;
        avatar = CircleAvatar(
          backgroundImage: (otherUser.avatarUrl != null && otherUser.avatarUrl!.isNotEmpty)
              ? NetworkImage(otherUser.avatarUrl!) : null,
          child: (otherUser.avatarUrl == null || otherUser.avatarUrl!.isEmpty)
              ? const Icon(Icons.person) : null,
        );
      }
    }

    return ListTile(
      leading: avatar,
      title: Text(title),
      subtitle: Text('Chia sẻ bài viết đến đây', style: TextStyle(color: Colors.grey[600])),
      onTap: onTap,
    );
  }
}

class _ReportDialogWidget extends StatefulWidget {
  const _ReportDialogWidget({
    required this.reasonPrefixes,
  });

  final List<String> reasonPrefixes;

  @override
  State<_ReportDialogWidget> createState() => _ReportDialogWidgetState();
}

class _ReportDialogWidgetState extends State<_ReportDialogWidget> {
  late final TextEditingController _descriptionController;
  String? _selectedPrefix;
  bool _isSubmitting = false; // Vẫn giữ để tránh nhấn đúp

  @override
  void initState() {
    super.initState();
    _descriptionController = TextEditingController();
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    super.dispose();
  }

  void _submitReport() {
    if (_selectedPrefix == null || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    final String description = _descriptionController.text.trim();
    final String finalReason =
        "[$_selectedPrefix] ${description.isNotEmpty ? description : '(Không có mô tả)'}";

    // Trả chuỗi 'finalReason' về cho hàm 'await showDialog'
    if (mounted) {
      Navigator.of(context).pop(finalReason);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Báo cáo bài viết'),
      // Content không đổi
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Vui lòng chọn lý do chính (bắt buộc):',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8.0,
              runSpacing: 4.0,
              children: widget.reasonPrefixes.map((prefix) {
                return ChoiceChip(
                  label: Text(prefix),
                  selected: _selectedPrefix == prefix,
                  onSelected: (isSelected) {
                    setState(() {
                      _selectedPrefix = isSelected ? prefix : null;
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Mô tả chi tiết (không bắt buộc)',
                hintText: 'Cung cấp thêm thông tin...',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () {
            // Trả 'null' về cho hàm 'await showDialog'
            Navigator.of(context).pop(null);
          },
          child: const Text('Hủy'),
        ),
        TextButton(
          // Nút Gửi gọi _submitReport (không async)
          onPressed: (_selectedPrefix == null || _isSubmitting) ? null : _submitReport,
          child: Text(
            'Gửi',
            style: TextStyle(
              color: _selectedPrefix == null
                  ? Colors.grey
                  : Theme.of(context).primaryColor,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
      ],
    );
  }
}