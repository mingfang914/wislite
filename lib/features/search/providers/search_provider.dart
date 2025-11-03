import 'package:flutter/material.dart';
import 'package:wislite/common/models/post_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/search/services/search_service.dart';

class SearchProvider with ChangeNotifier {
  final SearchService _searchService = SearchService();

  // Trạng thái tìm kiếm User
  bool _isSearchingUsers = false;
  String _userQuery = '';
  List<UserModel> _userResults = [];

  bool get isSearchingUsers => _isSearchingUsers;
  String get userQuery => _userQuery;
  List<UserModel> get userResults => _userResults;

  // Trạng thái tìm kiếm Post
  bool _isSearchingPosts = false;
  String _postQuery = '';
  List<Post> _postResults = [];
  SearchType _searchType = SearchType.content; // Mặc định tìm theo nội dung

  bool get isSearchingPosts => _isSearchingPosts;
  String get postQuery => _postQuery;
  List<Post> get postResults => _postResults;
  SearchType get searchType => _searchType;

  // Hàm tìm kiếm User
  Future<void> searchUsers(String query) async {
    _userQuery = query;
    if (query.isEmpty) {
      _userResults = [];
      _isSearchingUsers = false;
      notifyListeners();
      return;
    }

    _isSearchingUsers = true;
    notifyListeners();

    _userResults = await _searchService.searchUsersByEmail(query);

    _isSearchingUsers = false;
    notifyListeners();
  }

  // Hàm đặt loại tìm kiếm Post
  void setPostSearchType(SearchType type) {
    _searchType = type;
    notifyListeners();
    // Có thể tự động tìm lại nếu cần
    // if (_postQuery.isNotEmpty) {
    //   searchPosts(_postQuery);
    // }
  }

  // Hàm tìm kiếm Post
  Future<void> searchPosts(String query) async {
    _postQuery = query;
    if (query.isEmpty) {
      _postResults = [];
      _isSearchingPosts = false;
      notifyListeners();
      return;
    }

    _isSearchingPosts = true;
    notifyListeners();

    if (_searchType == SearchType.hashtag) {
      _postResults = await _searchService.searchPostsByHashtag(query);
    } else {
      _postResults = await _searchService.searchPostsByContent(query);
    }

    _isSearchingPosts = false;
    notifyListeners();
  }

  // Xóa kết quả tìm kiếm user
  void clearUserSearch() {
    _userQuery = '';
    _userResults = [];
    _isSearchingUsers = false;
    notifyListeners();
  }

  // Xóa kết quả tìm kiếm post
  void clearPostSearch() {
    _postQuery = '';
    _postResults = [];
    _isSearchingPosts = false;
    notifyListeners();
  }
}

enum SearchType { content, hashtag }
