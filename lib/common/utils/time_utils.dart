import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:timeago/timeago.dart' as timeago;

class TimeUtils {

  static void initializeTimeago() {
    timeago.setLocaleMessages('vi', timeago.ViMessages());
  }

  static String getTimeAgo(Timestamp timestamp) {
    final DateTime dateTime = timestamp.toDate();
    return timeago.format(dateTime, locale: 'vi');
  }

  /// Định dạng timestamp cho tin nhắn với logic phức tạp.
  static String formatMessageTimestamp(Timestamp timestamp) {
    final DateTime messageTime = timestamp.toDate();
    final DateTime now = DateTime.now();

    final bool isToday = now.year == messageTime.year &&
        now.month == messageTime.month &&
        now.day == messageTime.day;

    if (isToday) {
      // Nếu là hôm nay, chỉ hiển thị giờ: "10:30 AM"
      return DateFormat.jm('vi_VN').format(messageTime);
    } else {
      // Nếu là ngày khác, hiển thị đầy đủ: "10:30 AM, 21 thg 10, 2025"
      return DateFormat.yMMMd('vi_VN').add_jm().format(messageTime);
    }
  }
}