import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/comment_model.dart';
import 'package:wislite/features/comment/providers/comment_provider.dart';
import 'package:wislite/features/comment/widgets/comment_item.dart';

class CommentList extends StatefulWidget {
  const CommentList({super.key});

  @override
  State<CommentList> createState() => _CommentListState();
}

class _CommentListState extends State<CommentList> {
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    // Thêm listener để phát hiện khi cuộn đến cuối và tải thêm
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
        _scrollController.position.maxScrollExtent - 200) {
      context.read<CommentProvider>().loadMoreComments();
    }
  }

  /// Hàm xử lý danh sách phẳng thành cấu trúc lồng nhau để hiển thị
  List<Widget> _buildCommentTree(List<CommentModel> comments) {
    List<Widget> tree = [];
    Map<String, List<CommentModel>> repliesMap = {};

    // 1. Phân loại comment gốc và reply
    for (var comment in comments) {
      if (comment.parentId == null) {
        // Comment gốc, sẽ được thêm trực tiếp vào tree
      } else {
        // Reply, thêm vào map theo parentId
        repliesMap.putIfAbsent(comment.parentId!, () => []).add(comment);
      }
    }

    // 2. Xây dựng cây widget
    for (var comment in comments) {
      if (comment.parentId == null) {
        // Thêm comment gốc
        tree.add(CommentItem(comment: comment, isReply: false));
        // Kiểm tra xem có reply nào cho comment gốc này không
        if (repliesMap.containsKey(comment.commentId)) {
          // Thêm các reply con (với isReply = true để thụt lề)
          for (var reply in repliesMap[comment.commentId]!) {
            // Sắp xếp reply theo thời gian nếu cần (list gốc đã sắp xếp)
            tree.add(CommentItem(comment: reply, isReply: true));
          }
        }
      }
    }
    return tree;
  }


  @override
  Widget build(BuildContext context) {
    final provider = context.watch<CommentProvider>();

    if (provider.isLoading && provider.comments.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }

    if (provider.error != null && provider.comments.isEmpty) {
      return Center(child: Text(provider.error!));
    }

    if (provider.comments.isEmpty) {
      return const Center(child: Text('Chưa có bình luận nào.'));
    }

    // Xử lý danh sách phẳng thành cây widget lồng nhau
    final commentWidgets = _buildCommentTree(provider.comments);

    return ListView.builder(
      shrinkWrap: true, // Cho phép ListView co lại theo nội dung
      physics: const NeverScrollableScrollPhysics(), // Tắt cuộn nội bộ của ListView
      itemCount: commentWidgets.length + (provider.isLoadingMore ? 1 : 0), // Hiển thị loading more
      itemBuilder: (context, index) {
        // Nếu là item cuối cùng VÀ đang tải thêm, hiển thị loading
        if (index == commentWidgets.length && provider.isLoadingMore) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 16.0),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        // Nếu index nằm trong phạm vi commentWidgets
        if (index < commentWidgets.length) {
          return commentWidgets[index];
        }
        return const SizedBox.shrink();
      },
    );
  }
}
