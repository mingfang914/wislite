import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/comment_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/comment/providers/comment_provider.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:wislite/features/profile/screens/profile_page.dart';

class CommentItem extends StatefulWidget {
  final CommentModel comment;
  final bool isReply;

  const CommentItem({super.key, required this.comment, this.isReply = false});

  @override
  State<CommentItem> createState() => _CommentItemState();
}

class _CommentItemState extends State<CommentItem> {
  // State để quản lý việc hiển thị ô chỉnh sửa
  bool _isEditing = false;
  late TextEditingController _editController;
  final FocusNode _editFocusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    // Khởi tạo controller với nội dung comment hiện tại
    _editController = TextEditingController(text: widget.comment.content);
  }

  @override
  void dispose() {
    _editController.dispose();
    _editFocusNode.dispose();
    super.dispose();
  }

  /// Hàm lưu nội dung đã chỉnh sửa
  void _saveEdit(BuildContext context) {
    final newContent = _editController.text.trim();
    // Chỉ gọi provider nếu nội dung thực sự thay đổi và không rỗng
    if (newContent.isNotEmpty && newContent != widget.comment.content) {
      context
          .read<CommentProvider>()
          .updateComment(widget.comment.commentId, newContent);
    }
    // Tắt chế độ chỉnh sửa bất kể có lưu hay không
    setState(() {
      _isEditing = false;
    });
  }

  /// Hàm hủy bỏ chỉnh sửa
  void _cancelEdit() {
    // Đặt lại nội dung trong controller về nội dung gốc
    _editController.text = widget.comment.content;
    setState(() {
      _isEditing = false;
    });
  }

  /// Hiển thị dialog xác nhận xóa
  void _showDeleteConfirmation(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: const Text('Bạn có chắc muốn xóa bình luận này?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Hủy')),
          TextButton(
            onPressed: () {
              Navigator.of(ctx).pop(); // Đóng dialog trước
              // Gọi hàm xóa từ provider
              context
                  .read<CommentProvider>()
                  .deleteComment(widget.comment.commentId);
            },
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Lấy provider và các state cần thiết
    final provider = context.watch<CommentProvider>();
    final isLikedByMe =
        provider.commentLikeStatus[widget.comment.commentId] ?? false;
    final isMyComment =
        widget.comment.userId == FirebaseAuth.instance.currentUser?.uid;
    final theme = Theme.of(context);
    // Tính padding thụt lề cho reply
    final double leftPadding = widget.isReply ? 40.0 : 0.0;

    // 1. Lấy UserDataProvider
    final userDataProvider = context.watch<UserDataProvider>();
    // 2. Lấy thông tin user MỚI NHẤT từ cache
    final UserModel? freshUser = userDataProvider.getUser(widget.comment.userId);

    // 3. Quyết định hiển thị thông tin nào
    final String usernameToShow;
    final String? avatarToShow;

    if (freshUser != null) {
      // Ưu tiên 1: Dùng dữ liệu mới nhất nếu có
      usernameToShow = freshUser.username;
      avatarToShow = freshUser.avatarUrl;
    } else {
      // Ưu tiên 2: Dùng dữ liệu cũ (stale) trong comment model làm fallback
      usernameToShow = widget.comment.username;
      avatarToShow = widget.comment.avatarUrl;

      // 4. Nếu không có, yêu cầu tải dữ liệu mới ở chế độ nền
      if (!userDataProvider.isLoadingUser(widget.comment.userId)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (context.mounted) {
            context
                .read<UserDataProvider>()
                .fetchUserIfNeeded(widget.comment.userId);
          }
        });
      }
    }

    // --- XỬ LÝ COMMENT ĐÃ BỊ XÓA ---
    if (widget.comment.isDeleted) {
      return Padding(
        padding: EdgeInsets.only(
            left: leftPadding, top: 8.0, bottom: 4.0, right: 16.0),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const CircleAvatar(radius: 18, backgroundColor: Colors.grey),
            const SizedBox(width: 10),
            Expanded(
              child: Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(15.0),
                ),
                child: Text(
                  widget.comment.content, // Nội dung là '[Bình luận đã bị xóa]'
                  style: TextStyle(
                      fontSize: 14,
                      fontStyle: FontStyle.italic,
                      color: Colors.grey[600]),
                ),
              ),
            ),
          ],
        ),
      );
    }

    // --- GIAO DIỆN COMMENT---
    return Padding(
      padding: EdgeInsets.only(
          left: leftPadding, top: 8.0, bottom: 4.0, right: 16.0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Avatar (nhấn để xem profile)
          GestureDetector(
            onTap: () {
              // Điều hướng đến trang Profile của người bình luận
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => ProfilePage(userId: widget.comment.userId)),
              );
            },
            child: CircleAvatar(
              radius: 18,
              backgroundImage: (avatarToShow != null && avatarToShow.isNotEmpty)
                  ? NetworkImage(avatarToShow)
                  : null,
              child: (avatarToShow == null || avatarToShow.isEmpty)
                  ? const Icon(Icons.person, size: 18)
                  : null,
            ),
          ),
          const SizedBox(width: 10),
          // Phần nội dung và tương tác
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildContentSection(context, isMyComment, usernameToShow),
                const SizedBox(height: 4),
                _buildActionRow(context, isMyComment, isLikedByMe, theme),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Widget xây dựng phần nội dung (hiển thị hoặc chỉnh sửa)
  Widget _buildContentSection(
      BuildContext context, bool isMyComment, String usernameToShow) {
    if (_isEditing) {
      // --- GIAO DIỆN KHI ĐANG CHỈNH SỬA ---
      return Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          TextField(
            controller: _editController,
            focusNode: _editFocusNode,
            autofocus: true,
            maxLines: null,
            keyboardType: TextInputType.multiline,
            style: const TextStyle(fontSize: 14),
            decoration: InputDecoration(
              isDense: true,
              contentPadding:
              const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey.shade400),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Theme.of(context).primaryColor),
              ),
            ),
          ),
          const SizedBox(height: 4),
          // Nút Hủy và Lưu
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              TextButton(
                onPressed: _cancelEdit,
                child: const Text('Hủy', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(50, 30),
                    foregroundColor: Colors.grey[700]),
              ),
              const SizedBox(width: 8),
              TextButton(
                onPressed: () => _saveEdit(context),
                child: const Text('Lưu', style: TextStyle(fontSize: 12)),
                style: TextButton.styleFrom(
                    padding: EdgeInsets.zero, minimumSize: const Size(50, 30)),
              ),
            ],
          )
        ],
      );
    } else {
      // --- GIAO DIỆN HIỂN THỊ BÌNH THƯỜNG ---
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(15.0),
          border: widget.comment.editedAt != null
              ? Border.all(color: Colors.grey.shade300, width: 0.5)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Tên người dùng (nhấn để xem profile)
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (_) =>
                          ProfilePage(userId: widget.comment.userId)),
                );
              },
              child: Text(
                  usernameToShow,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13)),
            ),
            const SizedBox(height: 4),
            // Nội dung bình luận
            Text(widget.comment.content, style: const TextStyle(fontSize: 14)),
          ],
        ),
      );
    }
  }

  /// Widget xây dựng hàng nút tương tác (Like, Reply, Time, Edit/Delete)
  Widget _buildActionRow(
      BuildContext context, bool isMyComment, bool isLikedByMe, ThemeData theme) {
    if (_isEditing) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(right: 4.0),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 8,
        runSpacing: 2,
        children: [
          // Nút Like
          InkWell(
            onTap: () => context
                .read<CommentProvider>()
                .toggleCommentLike(widget.comment.commentId),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
              child: Text(
                'Thích',
                style: TextStyle(
                  fontSize: 12,
                  color: isLikedByMe ? theme.primaryColor : Colors.grey[600],
                  fontWeight: isLikedByMe ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
          ),

          // Số lượt thích
          if (widget.comment.likeCount > 0) ...[
            Icon(Icons.thumb_up, color: Colors.blue.shade600, size: 14),
            Text(
              widget.comment.likeCount.toString(),
              style: TextStyle(fontSize: 12, color: Colors.grey[600]),
            ),
          ],

          // Nút Reply
          InkWell(
            onTap: () =>
                context.read<CommentProvider>().setReplyingTo(widget.comment),
            borderRadius: BorderRadius.circular(4),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4.0, vertical: 2.0),
              child: Text('Phản hồi',
                  style: TextStyle(fontSize: 12, color: Colors.grey[600])),
            ),
          ),

          // Thời gian đăng
          Text(
            TimeUtils.getTimeAgo(widget.comment.createdAt),
            style: TextStyle(fontSize: 12, color: Colors.grey[600]),
          ),

          // (Đã chỉnh sửa)
          if (widget.comment.editedAt != null)
            Tooltip(
              message:
              'Đã chỉnh sửa lúc: ${TimeUtils.formatMessageTimestamp(widget.comment.editedAt!)}',
              child: Text(
                '(đã sửa)',
                style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey[500],
                    fontStyle: FontStyle.italic),
              ),
            ),

          // Nút Edit/Delete (chỉ chủ comment)
          if (isMyComment)
            PopupMenuButton<String>(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: Icon(Icons.more_horiz, size: 18, color: Colors.grey[600]),
              tooltip: 'Tùy chọn',
              onSelected: (String result) {
                if (result == 'edit') {
                  setState(() => _isEditing = true);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _editFocusNode.requestFocus();
                  });
                } else if (result == 'delete') {
                  _showDeleteConfirmation(context);
                }
              },
              itemBuilder: (BuildContext context) => const [
                PopupMenuItem<String>(
                  value: 'edit',
                  height: 40,
                  child: Row(children: [
                    Icon(Icons.edit, size: 18),
                    SizedBox(width: 8),
                    Text('Chỉnh sửa')
                  ]),
                ),
                PopupMenuItem<String>(
                  value: 'delete',
                  height: 40,
                  child: Row(children: [
                    Icon(Icons.delete, size: 18, color: Colors.red),
                    SizedBox(width: 8),
                    Text('Xóa', style: TextStyle(color: Colors.red))
                  ]),
                ),
              ],
            ),
        ],
      ),
    );
  }
}