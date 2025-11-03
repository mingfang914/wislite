import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:wislite/features/home/widgets/post_card.dart';
import 'package:wislite/features/search/providers/search_provider.dart';

class PostSearchPage extends StatefulWidget {
  const PostSearchPage({super.key});

  @override
  State<PostSearchPage> createState() => _PostSearchPageState();
}

class _PostSearchPageState extends State<PostSearchPage> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        context.read<SearchProvider>().clearPostSearch();
      }
    });
    super.dispose();
  }

  void _performSearch() {
    context.read<SearchProvider>().searchPosts(_searchController.text);
  }

  @override
  Widget build(BuildContext context) {
    final searchProvider = context.watch<SearchProvider>();

    return Scaffold(
      appBar: AppBar(
        title: TextField(
          controller: _searchController,
          autofocus: true,
          decoration: InputDecoration(
            hintText: 'Tìm bài viết theo nội dung hoặc #hashtag...',
            border: InputBorder.none,
            suffixIcon: _searchController.text.isNotEmpty
                ? IconButton(
              icon: const Icon(Icons.clear),
              onPressed: () {
                _searchController.clear();
                searchProvider.clearPostSearch();
              },
            )
                : null,
          ),
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _performSearch(),
        ),
      ),
      body: Column(
        children: [
          // Lựa chọn tìm theo Content hay Hashtag
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8.0),
            child: SegmentedButton<SearchType>(
              segments: const <ButtonSegment<SearchType>>[
                ButtonSegment<SearchType>(value: SearchType.content, label: Text('Nội dung')),
                ButtonSegment<SearchType>(value: SearchType.hashtag, label: Text('#Hashtag')),
              ],
              selected: <SearchType>{searchProvider.searchType},
              onSelectionChanged: (Set<SearchType> newSelection) {
                context.read<SearchProvider>().setPostSearchType(newSelection.first);
                // Tự động tìm lại khi đổi loại
                if (_searchController.text.isNotEmpty) {
                  _performSearch();
                }
              },
            ),
          ),
          // Kết quả tìm kiếm
          Expanded(
            child: searchProvider.isSearchingPosts
                ? const Center(child: CircularProgressIndicator())
                : searchProvider.postResults.isEmpty && searchProvider.postQuery.isNotEmpty
                ? const Center(child: Text('Không tìm thấy bài viết nào.'))
                : ListView.builder(
              itemCount: searchProvider.postResults.length,
              itemBuilder: (context, index) {
                return PostCard(post: searchProvider.postResults[index]);
              },
            ),
          ),
        ],
      ),
    );
  }
}
