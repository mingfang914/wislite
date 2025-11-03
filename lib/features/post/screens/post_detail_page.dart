import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/features/comment/providers/comment_provider.dart';
import 'package:wislite/features/comment/widgets/comment_input.dart';
import 'package:wislite/features/comment/widgets/comment_list.dart';
import 'package:wislite/features/home/widgets/post_card.dart';

class PostDetailPage extends StatelessWidget {
  final Post post;

  const PostDetailPage({super.key, required this.post});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => CommentProvider(post.postId),
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Bài viết'),
        ),
        body: Column(
          children: [
            // Phần hiển thị nội dung bài đăng
            Expanded(
              child: SingleChildScrollView( // Cho phép cuộn nếu nội dung dài
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildPostContent(context),
                    const Divider(height: 1),
                    const Padding(
                      padding: EdgeInsets.all(16.0),
                      child: Text('Bình luận', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    // --- Phần hiển thị danh sách bình luận ---
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16.0),
                      child: Consumer<CommentProvider>( // Consumer để lấy comments
                          builder: (context, commentProvider, _) {
                            // Hiển thị loading ban đầu cho comments
                            if (commentProvider.isLoading && commentProvider.comments.isEmpty) {
                              return const Center(child: Padding(
                                padding: EdgeInsets.all(20.0),
                                child: CircularProgressIndicator(),
                              ));
                            }
                            // Hiển thị danh sách bình luận (CommentList tự xử lý loading more)
                            return const CommentList();
                          }
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // --- Phần nhập bình luận (luôn ở dưới cùng) ---
            const CommentInput(),
          ],
        ),
      ),
    );
  }

  // Hàm helper để xây dựng phần hiển thị nội dung bài đăng
  Widget _buildPostContent(BuildContext context) {
    return PostCard(post: post, isDetailPage: true);
  }
}
