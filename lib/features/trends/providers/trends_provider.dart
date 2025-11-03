import 'package:flutter/material.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/features/home/services/post_service.dart';

class TrendsProvider with ChangeNotifier {
  final PostService _postService = PostService();

  Map<String, int> _hashtagCounts = {};
  bool _isLoading = false;

  List<MapEntry<String, int>> get sortedHashtags => _sortedHashtags;
  List<MapEntry<String, int>> _sortedHashtags = []; // Cache lại

  bool get isLoading => _isLoading;

  TrendsProvider() {
    fetchRecentTrends(); // Tải khi provider được tạo
  }

  Future<void> fetchRecentTrends() async {
    _isLoading = true;
    _hashtagCounts = {}; // Reset
    notifyListeners();

    try {
      // 1. Lấy 100 bài viết mới nhất
      final List<Post> recentPosts = await _postService.getRecentPostsForTrends();

      // 2. Tổng hợp (aggregate) trên client
      for (final post in recentPosts) {
        if (post.hashtag != null) {
          for (final tag in post.hashtag!) {
            // Tăng bộ đếm cho hashtag này
            _hashtagCounts[tag] = (_hashtagCounts[tag] ?? 0) + 1;
          }
        }
      }

      // 3. Sắp xếp kết quả
      _sortedHashtags = _hashtagCounts.entries.toList();
      _sortedHashtags.sort((a, b) => b.value.compareTo(a.value)); // Sắp xếp giảm dần

    } catch (e) {
      print("Lỗi fetchRecentTrends: $e");
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
