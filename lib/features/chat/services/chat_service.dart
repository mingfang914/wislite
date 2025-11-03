import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/friends/services/friends_service.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FriendsService _friendsService = FriendsService();

  static const String aiUserId = "gemini_ai_user_id";
  static const String aiChatPrefix = "ai_chat_";
  // =======================================================
  // CÁC HÀM LẤY DỮ LIỆU (STREAM)
  // =======================================================

  /// Lấy stream của tất cả các cuộc trò chuyện mà người dùng tham gia (giữ nguyên)
  Stream<QuerySnapshot> getChatRoomsStream() {
    final currentUserId = _auth.currentUser!.uid;
    return _firestore
        .collection('chats')
        .where('members', arrayContains: currentUserId)
        .orderBy('updatedAt', descending: true)
        .snapshots();
  }

  /// Lấy stream của các tin nhắn trong một cuộc trò chuyện (giữ nguyên)
  Stream<QuerySnapshot> getMessagesStream(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  // =======================================================
  // CÁC HÀM TẠO VÀ KHỞI TẠO CHAT
  // =======================================================

  Future<void> getOrCreateAiChatRoom() async {
    if (_auth.currentUser == null) {
      print("AI CHAT: User is null, cannot create room."); // <-- Log
      return;
    }
    final currentUserId = _auth.currentUser!.uid;
    final aiChatId = "$aiChatPrefix$currentUserId";

    final chatDocRef = _firestore.collection('chats').doc(aiChatId);
    final docSnapshot = await chatDocRef.get();

    if (!docSnapshot.exists) {
      final chatData = {
        'chatId': aiChatId,
        'chatName': 'Gemini AI',
        'chatAvatarUrl': null,
        'isGroup': false,
        'members': [currentUserId, aiUserId]..sort(),
        'lastMessage': 'Hãy hỏi tôi bất cứ điều gì!',
        'updatedAt': Timestamp.now(),
      };

      print("AI CHAT: Creating new room $aiChatId");
      print("AI CHAT: Members being set: ${chatData['members']}");
      // --------------------------

      await chatDocRef.set(chatData);
    }
  }
  /// Đồng bộ danh sách bạn bè sang các cuộc trò chuyện.
  /// Chạy ở chế độ nền để đảm bảo mỗi người bạn đều có một cuộc trò chuyện.
  Future<void> initializeChatsForFriends() async {
    print("Bắt đầu đồng bộ bạn bè sang chat...");
    final List<UserModel> friends = await _friendsService.getFriendsList();
    if (friends.isEmpty) return;

    // Dùng Future.wait để thực hiện các lệnh kiểm tra song song, tăng hiệu năng
    await Future.wait(friends.map((friend) => getOrCreateChatWithUser(friend.uid)));
    print("Đồng bộ hoàn tất!");
  }

  Future<String> createGroupChatRoom({
    required List<String> memberIds,
    required String groupName,
  }) async {
    final currentUserId = _auth.currentUser!.uid;
    // Đảm bảo người tạo nhóm luôn có trong danh sách thành viên
    if (!memberIds.contains(currentUserId)) {
      memberIds.insert(0, currentUserId);
    }

    final chatDoc = _firestore.collection('chats').doc();
    final chatData = {
      'chatId': chatDoc.id,
      'chatName': groupName,
      'chatAvatarUrl': null,
      'isGroup': true,
      'members': memberIds,
      'lastMessage': '$groupName đã được tạo.',
      'updatedAt': Timestamp.now(),
    };

    await chatDoc.set(chatData);
    return chatDoc.id; // Trả về ID của nhóm mới
  }

  Future<String> getOrCreateChatWithUser(
      String otherUserId, {
        bool sendInitialMessage = false,
        String initialMessage = "Xin chào! Mình tìm thấy bạn từ email!",
      }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Người dùng chưa đăng nhập!");
    final currentUserId = currentUser.uid;

    if (currentUserId == otherUserId) {
      throw Exception("Không thể bắt đầu cuộc trò chuyện với chính mình.");
    }

    List<String> memberIds = [currentUserId, otherUserId]..sort();
    String compositeChatId = memberIds.join('_');

    final chatDocRef = _firestore.collection('chats').doc(compositeChatId);
    final docSnapshot = await chatDocRef.get();

    if (docSnapshot.exists) {
      print("Chat room đã tồn tại: $compositeChatId");
      return docSnapshot.id;
    } else {
      print("Tạo chat room mới: $compositeChatId");
      final chatData = {
        'chatId': chatDocRef.id,
        'chatName': null,
        'chatAvatarUrl': null,
        'isGroup': false,
        'members': memberIds,
        // Cập nhật lastMessage thành tin nhắn khởi đầu nếu có
        'lastMessage': sendInitialMessage ? initialMessage : 'Hãy bắt đầu cuộc trò chuyện!',
        'updatedAt': Timestamp.now(),
      };
      await chatDocRef.set(chatData);

      if (sendInitialMessage) {
        print("Gửi tin nhắn khởi đầu cho chat: $compositeChatId");
        await sendMessage(chatDocRef.id, initialMessage);
      }

      return chatDocRef.id;
    }
  }

  /// Lưu tin nhắn do AI gửi vào Firestore
  Future<void> saveAiMessage(String chatId, String text) async {
    // Đảm bảo chat ID này là của AI
    if (!chatId.startsWith(aiChatPrefix)) {
      print("Lỗi: Cố gắng lưu tin nhắn AI vào phòng chat thường");
      return;
    }

    final messageData = {
      'senderId': aiUserId,
      'text': text,
      'imageUrl': null,
      'createdAt': Timestamp.now(),
    };

    final WriteBatch batch = _firestore.batch();
    final messageDoc = _firestore.collection('chats').doc(chatId).collection('messages').doc();
    batch.set(messageDoc, messageData);

    final chatDoc = _firestore.collection('chats').doc(chatId);
    batch.update(chatDoc, {
      'lastMessage': text,
      'updatedAt': Timestamp.now(),
    });

    await batch.commit();
  }

  /// Gửi một tin nhắn (Cập nhật để dùng lại trong getOrCreateChatWithUser)
  Future<void> sendMessage(String chatId, String text) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Người dùng chưa đăng nhập!");
    final currentUserId = currentUser.uid;

    final messageData = {
      'senderId': currentUserId,
      'text': text,
      'imageUrl': null,
      'createdAt': Timestamp.now(),
    };

    final WriteBatch batch = _firestore.batch();
    final messageDoc = _firestore.collection('chats').doc(chatId).collection('messages').doc();
    batch.set(messageDoc, messageData);
    final chatDoc = _firestore.collection('chats').doc(chatId);
    batch.update(chatDoc, {
      'lastMessage': text,
      'updatedAt': Timestamp.now(),
    });
    await batch.commit();
  }

  // Tìm người dùng bằng email
  Future<UserModel?> findUserByEmail(String email) async {
    final snapshot = await _firestore
        .collection('users')
        .where('email', isEqualTo: email)
        .limit(1)
        .get();

    if (snapshot.docs.isNotEmpty) {
      return UserModel.fromFirestore(snapshot.docs.first);
    }
    return null;
  }

  /// Gửi một bài post (dạng text) đến phòng chat của BẠN BÈ
  Future<void> sendPostAsMessage({
    required String chatId,
    required String postContent,
    required String? postImageUrl,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Người dùng chưa đăng nhập!");

    // Định dạng tin nhắn
    String messageText = "Tôi muốn chia sẻ bài viết này với bạn: \n\n\"$postContent\"";

    // Thêm URL hình ảnh nếu có
    if (postImageUrl != null && postImageUrl.isNotEmpty) {
      messageText += "\n\n$postImageUrl";
    }

    // Tái sử dụng hàm sendMessage của bạn
    await sendMessage(chatId, messageText);
  }

  /// Gửi một bài post đến AI với prompt tùy chỉnh
  Future<void> sendPostToAi({
    required String aiChatId,
    required String postContent,
    required String? postImageUrl,
  }) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Người dùng chưa đăng nhập!");

    // 1. Tạo prompt tùy chỉnh theo yêu cầu của bạn
    String userPrompt = "Hãy giúp tôi tìm hiểu thêm về nội dung của bài viết này: \n\n\"$postContent\"";

    // Thêm context hình ảnh (dưới dạng URL)
    if (postImageUrl != null && postImageUrl.isNotEmpty) {
      userPrompt += "\n\n(Hình ảnh liên quan: $postImageUrl)";
    }

    // 2. Gửi tin nhắn của user.
    // Logic trong ChatDetailPage (hoặc Cloud Function) sẽ tự động
    // lấy tin nhắn này và gửi đến Gemini.
    await sendMessage(aiChatId, userPrompt);
  }

  // Tạo một cuộc trò chuyện mới (cả 1-1 và nhóm)
  Future<String> createChatRoom({
    required List<String> memberIds,
    String? groupName,
    bool isGroup = false,
  }) async {
    final currentUserId = _auth.currentUser!.uid;
    if (!memberIds.contains(currentUserId)) {
      memberIds.insert(0, currentUserId);
    }

    // Đối với chat 1-1, kiểm tra xem đã tồn tại chưa để tránh trùng lặp
    if (!isGroup && memberIds.length == 2) {
      String otherUserId = memberIds.firstWhere((id) => id != currentUserId);
      QuerySnapshot existingChat = await _firestore
          .collection('chats')
          .where('isGroup', isEqualTo: false)
          .where('members', arrayContains: currentUserId)
          .get();

      for (var doc in existingChat.docs) {
        List<String> members = List<String>.from(doc['members']);
        if (members.contains(otherUserId)) {
          return doc.id; // Trả về chat đã tồn tại
        }
      }
    }

    final chatDoc = _firestore.collection('chats').doc();
    final chatData = {
      'chatId': chatDoc.id,
      'chatName': groupName,
      'chatAvatarUrl': null,
      'isGroup': isGroup,
      'members': memberIds,
      'lastMessage': 'Cuộc trò chuyện đã được tạo.',
      'updatedAt': Timestamp.now(),
    };

    await chatDoc.set(chatData);
    return chatDoc.id;
  }


  Future<void> editMessage(String chatId, String messageId, String newText) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Chưa đăng nhập!");

    final messageRef = _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .doc(messageId);

    // Kiểm tra quyền sở hữu (nên làm ở client trước khi gọi)
    final doc = await messageRef.get();
    if (!doc.exists || doc.get('senderId') != currentUser.uid) {
      throw Exception("Không có quyền chỉnh sửa tin nhắn này!");
    }

    await messageRef.update({
      'text': newText,
      'editedAt': Timestamp.now(),
    });
  }

  Future<void> deleteMessage(String chatId, String messageId) async {
    final currentUser = _auth.currentUser;
    if (currentUser == null) throw Exception("Chưa đăng nhập!");

    final messageRef = _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .doc(messageId);

    // Kiểm tra quyền sở hữu
    final doc = await messageRef.get();
    if (!doc.exists || doc.get('senderId') != currentUser.uid) {
      throw Exception("Không có quyền xóa tin nhắn này!");
    }

    await messageRef.update({
      'text': 'Tin nhắn này đã bị xóa',
      'isDeleted': true,
    });
  }
}