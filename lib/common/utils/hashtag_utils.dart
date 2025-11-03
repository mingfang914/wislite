class HashtagUtils {

  /// Tách chuỗi người dùng nhập thành danh sách các hashtag chuẩn hóa.
  /// Ví dụ: " #flutter  wisApp , #dart lang " -> ["#flutter", "#wisapp", "#dartlang"]
  static List<String>? parseHashtags(String? input) {
    if (input == null || input.trim().isEmpty) {
      return null;
    }

    // Tách chuỗi bằng dấu cách hoặc dấu phẩy, loại bỏ khoảng trắng thừa
    final parts = input.split(RegExp(r'[\s,]+')).where((s) => s.isNotEmpty);

    // Chuẩn hóa từng phần: thêm '#', viết thường, loại bỏ ký tự đặc biệt khác
    final hashtag = parts.map((part) {
      String cleaned = part.replaceAll(RegExp(r'[^\w]'), ''); // Chỉ giữ chữ và số
      if (cleaned.isEmpty) return null; // Bỏ qua nếu rỗng sau khi làm sạch
      return '#${cleaned.toLowerCase()}';
    }).whereType<String>() // Loại bỏ các giá trị null
        .toSet() // Loại bỏ hashtag trùng lặp
        .toList();

    return hashtag.isEmpty ? null : hashtag;
  }

  /// Chuẩn hóa một hashtag đơn lẻ cho việc tìm kiếm.
  /// Ví dụ: " flutter Dev " -> "#flutterdev"
  static String formatSearchHashtag(String query) {
    String cleaned = query.replaceAll(RegExp(r'[^\w]'), '').toLowerCase();
    if (!cleaned.startsWith('#')) {
      return '#$cleaned';
    }
    return cleaned;
  }
}