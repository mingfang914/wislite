import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/user_model.dart';

class FriendsService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;

  // =======================================================
  // CÁC HÀM LẤY DANH SÁCH
  // =======================================================

  /// Lấy danh sách người dùng gợi ý.
  /// Logic: Lấy những người dùng mới nhất MÀ CHƯA CÓ MỐI QUAN HỆ GÌ.
  Future<List<UserModel>> getSuggestedUsers() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return [];

    try {
      // BƯỚC 1: Lấy ID của tất cả những người đã có mối quan hệ (bạn bè, đang chờ...)
      final friendsSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('friends')
          .get();

      // Tạo một Set các ID cần loại trừ, bắt đầu bằng chính mình
      final excludedIds = {currentUser.uid};
      for (var doc in friendsSnapshot.docs) {
        excludedIds.add(doc.id);
      }

      // BƯỚC 2 Lấy một danh sách lớn hơn những người dùng mới nhất
      // và thực hiện lọc ở phía client để tránh lỗi 'invalid-argument'.
      final snapshot = await _firestore
          .collection('users')
          .orderBy('createdAt', descending: true)
          .limit(100) // Lấy 100 người dùng mới nhất
          .get();

      // BƯỚC 3: Lọc ra những người không nằm trong danh sách loại trừ
      final users = snapshot.docs
          .map((doc) => UserModel.fromFirestore(doc))
          .where((user) => !excludedIds.contains(user.uid)) // Lọc ở đây
          .take(20) // Lấy 20 người đầu tiên sau khi lọc
          .toList();

      return users;
    } catch (e) {
      print("Lỗi getSuggestedUsers: $e");
      return [];
    }
  }

  Future<int> getFriendsCount(String userId) async {
    try {
      // Dùng aggregate query để đếm hiệu quả hơn
      final aggregateQuery = _firestore
          .collection('users')
          .doc(userId)
          .collection('friends')
          .where('status', isEqualTo: 'accepted')
          .count(); // Chỉ cần đếm

      final snapshot = await aggregateQuery.get();
      return snapshot.count ?? 0;
    } catch (e) {
      print("Lỗi getFriendsCount for $userId: $e");
      return 0;
    }
  }

  /// Lấy danh sách lời mời đã nhận (status == 'pending_received')
  Future<List<UserModel>> getFriendRequests() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return [];
    try {
      final requestSnapshot = await _firestore.collection('users').doc(currentUser.uid)
          .collection('friends').where('status', isEqualTo: 'pending_received').get();
      if (requestSnapshot.docs.isEmpty) return [];
      final requestorIds = requestSnapshot.docs.map((doc) => doc.id).toList();
      final usersSnapshot = await _firestore.collection('users')
          .where(FieldPath.documentId, whereIn: requestorIds).get();
      return usersSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    } catch (e) { print("Lỗi getFriendRequests: $e"); return []; }
  }

  /// Lấy danh sách bạn bè (status == 'accepted')
  Future<List<UserModel>> getFriendsList() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return [];
    try {
      final friendsSnapshot = await _firestore.collection('users').doc(currentUser.uid)
          .collection('friends').where('status', isEqualTo: 'accepted').get();
      if (friendsSnapshot.docs.isEmpty) return [];
      final friendIds = friendsSnapshot.docs.map((doc) => doc.id).toList();
      final usersSnapshot = await _firestore.collection('users')
          .where(FieldPath.documentId, whereIn: friendIds).get();
      return usersSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    } catch (e) { print("Lỗi getFriendsList: $e"); return []; }
  }


  // =======================================================
  // CÁC HÀM KIỂM TRA TRẠNG THÁI VÀ HÀNH ĐỘNG
  // =======================================================

  /// Lấy stream trạng thái bạn bè với một người (real-time)
  Stream<String> getFriendshipStatusStream(String otherUserId) {
    final currentUserId = _auth.currentUser!.uid;
    return _firestore.collection('users').doc(currentUserId).collection('friends')
        .doc(otherUserId).snapshots().map((snapshot) {
      if (!snapshot.exists) return 'not_friends';
      return snapshot.data()?['status'] ?? 'not_friends';
    });
  }

  /// Gửi lời mời kết bạn
  Future<void> sendFriendRequest(String otherUserId) async {
    final currentUserId = _auth.currentUser!.uid;
    final batch = _firestore.batch();
    final myFriendDoc = _firestore.collection('users').doc(currentUserId).collection('friends').doc(otherUserId);
    batch.set(myFriendDoc, {'status': 'pending_sent'});
    final theirFriendDoc = _firestore.collection('users').doc(otherUserId).collection('friends').doc(currentUserId);
    batch.set(theirFriendDoc, {'status': 'pending_received'});
    await batch.commit();
  }

  /// Hủy lời mời đã gửi
  Future<void> cancelFriendRequest(String otherUserId) async {
    final currentUserId = _auth.currentUser!.uid;
    final batch = _firestore.batch();
    final myFriendDoc = _firestore.collection('users').doc(currentUserId).collection('friends').doc(otherUserId);
    batch.delete(myFriendDoc);
    final theirFriendDoc = _firestore.collection('users').doc(otherUserId).collection('friends').doc(currentUserId);
    batch.delete(theirFriendDoc);
    await batch.commit();
  }

  /// Lấy danh sách lời mời đã gửi (status == 'pending_sent')
  Future<List<UserModel>> getSentRequests() async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) return [];

    try {
      final sentSnapshot = await _firestore
          .collection('users')
          .doc(currentUser.uid)
          .collection('friends')
          .where('status', isEqualTo: 'pending_sent')
          .get();

      if (sentSnapshot.docs.isEmpty) return [];
      final sentIds = sentSnapshot.docs.map((doc) => doc.id).toList();

      final usersSnapshot = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: sentIds)
          .get();

      return usersSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    } catch (e) {
      print("Lỗi getSentRequests: $e");
      return [];
    }
  }

  /// Chấp nhận lời mời kết bạn
  Future<void> acceptFriendRequest(String otherUserId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("User not logged in");
    final currentUserId = currentUser.uid;
    final batch = _firestore.batch();

    // Tài liệu trong danh sách của mình
    final myFriendDoc = _firestore.collection('users').doc(currentUserId).collection('friends').doc(otherUserId);
    // Tài liệu trong danh sách của người kia
    final theirFriendDoc = _firestore.collection('users').doc(otherUserId).collection('friends').doc(currentUserId);

    // Thao tác này sẽ cập nhật nếu doc tồn tại, hoặc tạo mới nếu đã bị xóa (do race condition)
    batch.set(myFriendDoc, {'status': 'accepted'}, SetOptions(merge: true));
    batch.set(theirFriendDoc, {'status': 'accepted'}, SetOptions(merge: true));

    try {
      await batch.commit();
      print("Accepted friend request between $currentUserId and $otherUserId");
    } catch(e) {
      print("Error committing acceptFriendRequest batch: $e");
      // Ném lại lỗi để Provider có thể xử lý hoàn tác UI nếu cần
      throw Exception("Failed to accept friend request.");
    }
  }

  /// Hủy kết bạn (cả hai đều có thể hủy)
  Future<void> removeFriend(String otherUserId) async {
    // Logic giống hệt như hủy lời mời: Xóa mối quan hệ
    await cancelFriendRequest(otherUserId);
  }

  // =======================================================
  // CÁC HÀM LẤY DỮ LIỆU (STREAM - REALTIME)
  // =======================================================

  ///Lấy stream danh sách bạn bè (status == 'accepted')
  Stream<List<UserModel>> getFriendsListStream() {
    final currentUserId = _auth.currentUser!.uid;
    // Lắng nghe subcollection 'friends'
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .where('status', isEqualTo: 'accepted')
        .snapshots() // <-- Trả về Stream
        .asyncMap((snapshot) async { // <-- Dùng asyncMap để xử lý "join"
      if (snapshot.docs.isEmpty) return []; // Nếu không có, trả về list rỗng

      // Lấy danh sách ID
      final friendIds = snapshot.docs.map((doc) => doc.id).toList();

      // Lấy UserModel từ các ID đó
      final usersSnapshot = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: friendIds)
          .get();

      return usersSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    });
  }

  ///Lấy stream lời mời đã nhận (status == 'pending_received')
  Stream<List<UserModel>> getFriendRequestsStream() {
    final currentUserId = _auth.currentUser!.uid;
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .where('status', isEqualTo: 'pending_received')
        .snapshots()
        .asyncMap((snapshot) async {
      if (snapshot.docs.isEmpty) return [];
      final requestorIds = snapshot.docs.map((doc) => doc.id).toList();
      final usersSnapshot = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: requestorIds)
          .get();
      return usersSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    });
  }

  /// Lấy stream lời mời đã gửi (status == 'pending_sent')
  Stream<List<UserModel>> getSentRequestsStream() {
    final currentUserId = _auth.currentUser!.uid;
    return _firestore
        .collection('users')
        .doc(currentUserId)
        .collection('friends')
        .where('status', isEqualTo: 'pending_sent')
        .snapshots()
        .asyncMap((snapshot) async {
      if (snapshot.docs.isEmpty) return [];
      final sentIds = snapshot.docs.map((doc) => doc.id).toList();
      final usersSnapshot = await _firestore
          .collection('users')
          .where(FieldPath.documentId, whereIn: sentIds)
          .get();
      return usersSnapshot.docs.map((doc) => UserModel.fromFirestore(doc)).toList();
    });
  }
}