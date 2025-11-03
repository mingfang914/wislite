import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/features/comment/providers/comment_provider.dart';

class CommentInput extends StatefulWidget {
  const CommentInput({super.key});

  @override
  State<CommentInput> createState() => _CommentInputState();
}

class _CommentInputState extends State<CommentInput> {
  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode(); // Để focus khi nhấn Reply

  @override
  void dispose() {
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _sendMessage(BuildContext context) {
    final provider = context.read<CommentProvider>();
    if (_controller.text.trim().isNotEmpty) {
      provider.postComment(_controller.text.trim());
      _controller.clear();
      _focusNode.unfocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    // Lắng nghe provider để cập nhật UI khi trạng thái replying thay đổi
    final provider = context.watch<CommentProvider>();

    // Tự động focus khi người dùng nhấn nút "Phản hồi"
    if (provider.replyingToCommentId != null && !_focusNode.hasFocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _focusNode.requestFocus();
      });
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            offset: const Offset(0, -1),
            blurRadius: 4,
            color: Colors.black.withOpacity(0.08),
          ),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min, // Chỉ chiếm chiều cao cần thiết
          children: [
            // Hiển thị "Đang phản hồi..." nếu có
            if (provider.replyingToUsername != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 4.0),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Đang phản hồi ${provider.replyingToUsername}...',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 16),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      onPressed: () {
                        context.read<CommentProvider>().setReplyingTo(null);
                        _focusNode.unfocus(); // Bỏ focus khi hủy reply
                      },
                    )
                  ],
                ),
              ),
            // Ô nhập liệu và nút gửi
            Row(
              children: [
                //IconButton(icon: const Icon(Icons.add_photo_alternate_outlined), onPressed: () {}),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    focusNode: _focusNode,
                    decoration: InputDecoration(
                      hintText: 'Viết bình luận...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25.0),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: Colors.grey[200],
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    ),
                    textCapitalization: TextCapitalization.sentences,
                    maxLines: null, // Cho phép nhiều dòng
                    onTap: () {
                      // Nếu đang nhấn vào ô nhập mà không phải đang reply, hủy trạng thái reply
                      if (provider.replyingToCommentId != null) {
                      }
                    },
                  ),
                ),
                IconButton(
                  icon: Icon(Icons.send, color: Theme.of(context).primaryColor),
                  onPressed: () => _sendMessage(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
