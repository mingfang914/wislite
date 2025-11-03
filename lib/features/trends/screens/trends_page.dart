import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/features/trends/providers/trends_provider.dart';
import 'package:wislite/features/search/providers/search_provider.dart';
import 'package:wislite/features/search/screens/post_search_page.dart';

class TrendsPage extends StatelessWidget {
  const TrendsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Xu hướng nổi bật'),
      ),
      body: Consumer<TrendsProvider>(
        builder: (context, provider, child) {
          if (provider.isLoading && provider.sortedHashtags.isEmpty) {
            return const Center(child: CircularProgressIndicator());
          }

          if (provider.sortedHashtags.isEmpty) {
            return const Center(child: Text('Không tìm thấy xu hướng nào.'));
          }

          // Hiển thị danh sách
          return RefreshIndicator(
            onRefresh: provider.fetchRecentTrends,
            child: ListView.builder(
              itemCount: provider.sortedHashtags.length,
              itemBuilder: (context, index) {
                final entry = provider.sortedHashtags[index];
                final String hashtag = entry.key;
                final int count = entry.value;

                return ListTile(
                  leading: const Icon(Icons.tag, color: Colors.grey),
                  title: Text(
                    hashtag,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('$count bài viết'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    // TÁI SỬ DỤNG LOGIC TÌM KIẾM BẠN ĐÃ CÓ
                    final searchProvider = context.read<SearchProvider>();
                    searchProvider.setPostSearchType(SearchType.hashtag);
                    // Tìm kiếm (loại bỏ dấu # ở đầu)
                    searchProvider.searchPosts(hashtag.substring(1));

                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const PostSearchPage()),
                    );
                  },
                );
              },
            ),
          );
        },
      ),
    );
  }
}