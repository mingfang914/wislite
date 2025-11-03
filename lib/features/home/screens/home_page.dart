import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/home/services/post_service.dart';
import 'package:wislite/features/home/widgets/post_card.dart';
import 'package:wislite/features/search/screens/post_search_page.dart';
import 'package:wislite/features/post/widgets/user_info_header.dart';


class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final PostService _postService = PostService();
  final GlobalKey<RefreshIndicatorState> _refreshIndicatorKey =
  GlobalKey<RefreshIndicatorState>();

  Future<void> _handleRefresh() async {
    setState(() {});
    await Future.delayed(const Duration(milliseconds: 500));
  }

  // ---XÂY DỰNG TITLE CHO APPBAR ---
  Widget _buildAppBarTitle(BuildContext context) {
    // Lấy UserDataProvider
    final userDataProvider = context.watch<UserDataProvider>();
    // Lấy ID người dùng hiện tại
    final currentUserId = FirebaseAuth.instance.currentUser?.uid;

    if (currentUserId == null) {
      return _buildDefaultLogo();
    }

    // Lấy thông tin user từ cache
    final UserModel? user = userDataProvider.getUser(currentUserId);

    // Nếu chưa có trong cache, yêu cầu tải và hiển thị loading
    if (user == null) {
      // Yêu cầu tải dữ liệu (an toàn, chỉ chạy 1 lần)
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          context.read<UserDataProvider>().fetchUserIfNeeded(currentUserId);
        }
      });
      // Hiển thị logo trong khi tải
      return _buildDefaultLogo();
    }

    // Nếu đã có dữ liệu user, hiển thị avatar và tên
    return Row(
      children: [
        Expanded(
        child: Align(
          alignment: Alignment.centerLeft,
          child: const UserInfoHeader(), // Avatar + tên user
          ),
        ),
      ],
    );
  }

  // Widget dự phòng (logo)
  Widget _buildDefaultLogo() {
    return Image.asset(
      'assets/logo.png',
      width: 80,
      errorBuilder: (context, error, stackTrace) =>
      const Text('WisLite', style: TextStyle(fontWeight: FontWeight.bold)),
    );
  }


  @override
  Widget build(BuildContext context) {

    return Scaffold(
      appBar: AppBar(
        title: _buildAppBarTitle(context),
        elevation: 1.0,
        actions: [
          IconButton(
            icon: const Icon(Icons.search_outlined),
            tooltip: 'Tìm kiếm bài viết',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PostSearchPage()),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<Post>>(
        stream: _postService.getPosts(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(child: Text('Đã xảy ra lỗi: ${snapshot.error}'));
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return const Center(child: Text('Chưa có bài viết nào.'));
          }

          final posts = snapshot.data!;

          return RefreshIndicator(
            key: _refreshIndicatorKey,
            onRefresh: _handleRefresh,
            child: ListView.builder(
              padding: const EdgeInsets.only(top: 8.0, bottom: 80.0),
              itemCount: posts.length,
              itemBuilder: (context, index) {
                return PostCard(key: ValueKey(posts[index].postId), post: posts[index]);
              },
            ),
          );
        },
      ),
    );
  }
}

