import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:wislite/common/models/chat_room_model.dart';
import 'package:wislite/common/models/message_model.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/chat/providers/chat_provider.dart';
import 'package:wislite/features/chat/services/chat_service.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

class ChatDetailPage extends StatefulWidget {
  final String? chatId;
  final ChatRoomModel? chatRoom;
  final String? otherUserId;

  const ChatDetailPage({
    super.key,
    this.chatId,
    this.chatRoom,
    this.otherUserId,
  }) : assert(
  (chatId != null && chatRoom != null && otherUserId == null) ||
      (otherUserId != null && chatId == null && chatRoom == null),
  "Provide either (chatId, chatRoom) OR otherUserId");

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;

  // --- STATE ĐỂ QUẢN LÝ THÔNG TIN CHAT ---
  String? _effectiveChatId; // ID chat cuối cùng (có thể là mới tạo hoặc có sẵn)
  ChatRoomModel? _effectiveChatRoom; // Dữ liệu chat room (để hiển thị AppBar...)
  bool _isLoadingChat = true; // Cờ báo đang tải/khởi tạo chat
  String? _errorMessage; // Lưu lỗi nếu có

  // State cho việc hiển thị timestamp khi nhấn
  String? _tappedMessageId;
// --- THÊM STATE CHO GEMINI ---
  late final GenerativeModel _geminiModel;
  bool _isAiChat = false; // Cờ báo đây là chat AI
  bool _isAiTyping = false; // Cờ báo AI đang "nhập..."

  // Cache lại tin nhắn để gửi history cho Gemini
  List<MessageModel> _messageHistory = [];

  @override
  void initState() {
    super.initState();
    _initializeChat(); // Bắt đầu quá trình lấy/tạo chat

    // Khởi tạo Gemini Model
    final apiKey = dotenv.env['GEMINI_API_KEY'];
    if (apiKey == null) {
      print('LỖI: Không tìm thấy GEMINI_API_KEY trong file .env');
      // Xử lý lỗi nghiêm trọng ở đây, ví dụ setState lỗi
      _errorMessage = "Không thể khởi tạo AI: Thiếu API Key.";
      return;
    }
    _geminiModel = GenerativeModel(
      model: 'gemini-2.5-flash',
      apiKey: apiKey,
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _showMessageOptions(MessageModel message) {
    // Chỉ chủ sở hữu mới thấy
    if (message.senderId != currentUserId) return;

    showModalBottomSheet(
      context: context,
      builder: (ctx) {
        return Wrap(
          children: <Widget>[
            ListTile(
              leading: const Icon(Icons.edit),
              title: const Text('Chỉnh sửa'),
              onTap: () {
                Navigator.of(ctx).pop();
                _showEditMessageDialog(message);
              },
            ),
            ListTile(
              leading: const Icon(Icons.delete, color: Colors.red),
              title: const Text('Xóa tin nhắn', style: TextStyle(color: Colors.red)),
              onTap: () async {
                Navigator.of(ctx).pop();
                try {
                  await _chatService.deleteMessage(
                    _effectiveChatId!,
                    message.messageId,
                  );
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Lỗi khi xóa: $e'), backgroundColor: Colors.red),
                  );
                }
              },
            ),
          ],
        );
      },
    );
  }

  /// Khởi tạo hoặc lấy thông tin cuộc trò chuyện dựa trên tham số đầu vào
  Future<void> _initializeChat() async {
    // Đặt lại trạng thái loading/error
    setState(() { _isLoadingChat = true; _errorMessage = null; });
    try {
      if (widget.chatId != null && widget.chatRoom != null) {
        // --- Trường hợp 1: Mở cuộc trò chuyện đã tồn tại ---
        _effectiveChatId = widget.chatId;
        _effectiveChatRoom = widget.chatRoom;
        print("Opening existing chat: $_effectiveChatId");

      } else if (widget.otherUserId != null) {
        // --- Trường hợp 2: Bắt đầu cuộc trò chuyện mới ---
        print("Initializing chat with: ${widget.otherUserId}");
        // Gọi provider để lấy hoặc tạo chatId
        final chatId = await context.read<ChatProvider>().startChatWithFriend(widget.otherUserId!);

        // Tạo một ChatRoomModel tạm thời để sử dụng ngay
        // Dữ liệu như lastMessage, updatedAt sẽ được cập nhật bởi stream sau
        _effectiveChatId = chatId;
        _effectiveChatRoom = ChatRoomModel(
          chatId: chatId,
          isGroup: false,
          members: [currentUserId, widget.otherUserId!]..sort(), // Luôn sắp xếp ID
          lastMessage: '', // Dữ liệu tạm thời
          updatedAt: Timestamp.now(), // Dữ liệu tạm thời
          chatName: null,
          chatAvatarUrl: null,
        );
        print("Chat initialized/found: $_effectiveChatId");

      } else {
        // Trường hợp không hợp lệ (đã được assert chặn)
        throw Exception("Invalid parameters provided to ChatDetailPage");
      }

      if (_effectiveChatId != null &&
          _effectiveChatId!.startsWith(ChatService.aiChatPrefix)) {
        setState(() { _isAiChat = true; });
      }

      if (mounted) {
        setState(() { _isLoadingChat = false; });
      }
    } catch (e) {
      print("Lỗi initializeChat: $e");
      if (mounted) {
        setState(() {
          _isLoadingChat = false;
          // Hiển thị lỗi cụ thể hơn nếu có thể
          _errorMessage = e is Exception ? e.toString() : "Không thể tải cuộc trò chuyện.";
        });
      }
    }
  }

  void _showEditMessageDialog(MessageModel message) {
    final TextEditingController editController = TextEditingController(text: message.text);

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: const Text('Chỉnh sửa tin nhắn'),
          content: TextField(
            controller: editController,
            autofocus: true, // Tự động focus vào TextField
            maxLines: null, // Cho phép nhiều dòng
            decoration: const InputDecoration(
              hintText: 'Nhập nội dung mới...',
            ),
          ),
          actions: [
            // Nút Hủy
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: const Text('Hủy'),
            ),
            // Nút Lưu
            TextButton(
              onPressed: () async {
                final newText = editController.text.trim();

                // Chỉ lưu nếu nội dung mới không rỗng VÀ khác với nội dung cũ
                if (newText.isNotEmpty && newText != message.text) {
                  // Đóng dialog trước khi gọi service
                  Navigator.of(ctx).pop();

                  try {
                    // Gọi service để cập nhật
                    await _chatService.editMessage(
                      _effectiveChatId!,
                      message.messageId, // Đảm bảo MessageModel có messageId
                      newText,
                    );
                  } catch (e) {
                    // Hiển thị lỗi nếu có
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(content: Text('Lỗi khi sửa tin nhắn: $e'), backgroundColor: Colors.red),
                      );
                    }
                  }
                } else {
                  // Nếu nội dung không đổi hoặc bị xóa trống, chỉ cần đóng dialog
                  Navigator.of(ctx).pop();
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        );
      },
    );
  }

  /// Gửi tin nhắn
  void _sendMessage() {
    // Chỉ gửi khi đã có chatId, không lỗi, không loading và có nội dung
    if (_effectiveChatId != null && !_isLoadingChat && _errorMessage == null && _messageController.text.trim().isNotEmpty) {

      final userMessage = _messageController.text.trim();
      _messageController.clear();

      // CHỈ gửi tin nhắn của user. StreamBuilder sẽ bắt tin nhắn này
      _chatService.sendMessage(_effectiveChatId!, userMessage);
      // -----------------

      // Cuộn xuống tin nhắn mới nhất
      Future.delayed(const Duration(milliseconds: 50), () {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(0.0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
        }
      });
    }
  }

  /// Kích hoạt Gemini dựa trên lịch sử tin nhắn
  Future<void> _triggerAiResponse(List<MessageModel> history) async {
    // Nếu AI đang gõ hoặc không có lịch sử, thì không làm gì cả
    if (_isAiTyping || history.isEmpty) return;

    // Kiểm tra lần nữa: tin nhắn cuối cùng phải là của user
    if (history.last.senderId != currentUserId) return;

    // Bật "typing" indicator
    setState(() { _isAiTyping = true; });

    try {
      // 1. Lấy tin nhắn cuối cùng của user làm prompt
      final userPrompt = history.last.text;

      // 2. Chuẩn bị ngữ cảnh (history) cho Gemini
      final geminiHistory = history
          .sublist(0, history.length - 1) // Lấy tất cả trừ tin nhắn cuối
          .map((msg) {
        return Content(
          msg.senderId == currentUserId ? 'user' : 'model',
          [TextPart(msg.text)],
        );
      }).toList();

      // 3. Khởi tạo chat session với history và gửi tin nhắn mới
      final chatSession = _geminiModel.startChat(history: geminiHistory);
      final response = await chatSession.sendMessage(Content.text(userPrompt));
      final aiResponseText = response.text;

      if (aiResponseText != null && aiResponseText.isNotEmpty) {
        // 4. Lưu tin nhắn trả lời của AI vào Firestore
        await _chatService.saveAiMessage(_effectiveChatId!, aiResponseText);
      }
    } catch (e) {
      print("Lỗi khi gọi Gemini (từ trigger): $e");
      await _chatService.saveAiMessage(_effectiveChatId!, "Xin lỗi, tôi gặp lỗi khi xử lý yêu cầu.");
    } finally {
      // Tắt "typing" indicator
      setState(() { _isAiTyping = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    // --- Lấy thông tin người kia để hiển thị AppBar ---
    // Xác định ID của người kia dựa trên _effectiveChatRoom (nếu là chat 1-1)
    String? appBarOtherUserId;
    if (_effectiveChatRoom != null && !_effectiveChatRoom!.isGroup) {
      appBarOtherUserId = _effectiveChatRoom!.members.firstWhere((id) => id != currentUserId, orElse: () => '');
    } else if (widget.otherUserId != null){
      // Dùng widget.otherUserId nếu là trường hợp bắt đầu chat mới
      appBarOtherUserId = widget.otherUserId;
    }

    // Lấy UserModel của người kia từ Provider
    final otherUser = appBarOtherUserId != null
        ? context.watch<UserDataProvider>().getUser(appBarOtherUserId)
        : null;

    // Yêu cầu UserDataProvider tải thông tin nếu chưa có
    if (appBarOtherUserId != null &&
        otherUser == null &&
        appBarOtherUserId != ChatService.aiUserId) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if(mounted) context.read<UserDataProvider>().fetchUserIfNeeded(appBarOtherUserId!);
      });
    }

    return Scaffold(
      appBar: AppBar(
        title: _buildAppBarTitle(context, otherUser),
      ),
      body: GestureDetector(
        // Nhấn ra ngoài để bỏ chọn tin nhắn
        onTap: () => setState(() => _tappedMessageId = null),
        child: Column(
          children: [
            Expanded(child: _buildChatContent()),
            if (_isAiTyping) _buildAiTypingIndicator(),
            _buildMessageInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildAiTypingIndicator() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
      color: Theme.of(context).cardColor,
      child: Row(
        children: [
          const CircleAvatar(
            radius: 16,
            child: Icon(Icons.auto_awesome, size: 18),
          ),
          const SizedBox(width: 12),
          Text(
            'Gemini đang trả lời...',
            style: TextStyle(fontStyle: FontStyle.italic, color: Colors.grey[600]),
          ),
          const SizedBox(width: 12),
          const SizedBox(
            width: 16, height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          )
        ],
      ),
    );
  }

  /// Xây dựng tiêu đề AppBar dựa trên loại chat và dữ liệu user
  Widget _buildAppBarTitle(BuildContext context, UserModel? otherUser) {
    // Ưu tiên hiển thị tên nhóm nếu có
    final bool isGroup = _effectiveChatRoom?.isGroup ?? widget.chatRoom?.isGroup ?? false;
    final String? groupName = _effectiveChatRoom?.chatName ?? widget.chatRoom?.chatName;

    if (isGroup) {
      return Text(groupName ?? 'Nhóm');
    }

    // (appBarOtherUserId được lấy từ bên ngoài hàm build)
    // Lấy ID người kia từ state (đã được _initializeChat gán)
    String? otherId;
    if (_effectiveChatRoom != null && !_effectiveChatRoom!.isGroup) {
      otherId = _effectiveChatRoom!.members.firstWhere((id) => id != currentUserId, orElse: () => '');
    }

    if (_isAiChat || otherId == ChatService.aiUserId) {
      return Row(
        children: [
          const CircleAvatar(
            radius: 20,
            child: Icon(Icons.auto_awesome, size: 20),
          ),
          const SizedBox(width: 12),
          // Lấy tên trực tiếp từ ChatRoomModel, không cần UserModel
          Text(_effectiveChatRoom?.chatName ?? 'Gemini AI'),
        ],
      );
    }
    return Row(
      children: [
        CircleAvatar(
          radius: 20,
          backgroundImage: (otherUser?.avatarUrl != null && otherUser!.avatarUrl!.isNotEmpty)
              ? NetworkImage(otherUser.avatarUrl!) : null,
          child: (otherUser?.avatarUrl == null || otherUser!.avatarUrl!.isEmpty)
              ? const Icon(Icons.person, size: 20) : null,
        ),
        const SizedBox(width: 12),
        // Hiển thị 'Đang tải...' nếu otherUser chưa có
        Text(otherUser?.username ?? 'Đang tải...'),
      ],
    );
  }

  /// Xây dựng nội dung chính của trang chat
  Widget _buildChatContent() {
    // Hiển thị loading khi đang khởi tạo chat
    if (_isLoadingChat) {
      return const Center(child: CircularProgressIndicator());
    }
    // Hiển thị lỗi nếu khởi tạo thất bại
    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Text(_errorMessage!, style: const TextStyle(color: Colors.red), textAlign: TextAlign.center),
        ),
      );
    }
    if (_effectiveChatId == null) {
      return const Center(child: Text('Không thể tải cuộc trò chuyện.'));
    }

    // Khi đã có chatId, hiển thị danh sách tin nhắn bằng StreamBuilder
    return StreamBuilder(
      stream: _chatService.getMessagesStream(_effectiveChatId!),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting && !snapshot.hasData) {
          // Chỉ hiển thị loading nếu chưa có dữ liệu cũ
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return const Center(child: Text('Lỗi tải tin nhắn.'));
        }
        if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
          return const Center(child: Text('Hãy bắt đầu cuộc trò chuyện!'));
        }
        final messages = snapshot.data!.docs;
        _messageHistory = messages
            .map((doc) => MessageModel.fromFirestore(doc))
            .toList()
            .reversed
            .toList();

        if (_isAiChat &&
            _messageHistory.isNotEmpty &&
            _messageHistory.last.senderId == currentUserId &&
            !_isAiTyping) {

          // Dùng addPostFrameCallback để gọi hàm sau khi build xong
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _triggerAiResponse(_messageHistory);
            }
          });
        }

        return ListView.builder(
          controller: _scrollController,
          reverse: true,
          itemCount: messages.length,
          itemBuilder: (context, index) {
            final currentMessage = MessageModel.fromFirestore(messages[index]);
            final isMe = currentMessage.senderId == currentUserId;
            bool showTimestampHeader = false;

            // --- Logic hiển thị Timestamp Header ---
            if (index == messages.length - 1) { // Tin nhắn cũ nhất
              showTimestampHeader = true;
            } else {
              final previousMessage = MessageModel.fromFirestore(messages[index + 1]);
              if (currentMessage.createdAt.toDate().difference(previousMessage.createdAt.toDate()).inMinutes > 10) {
                showTimestampHeader = true;
              }
            }

            return _MessageBubble(
              message: currentMessage,
              isMe: isMe,
              showTimestampHeader: showTimestampHeader,
              isTapped: _tappedMessageId == currentMessage.messageId,
              onTap: () {
                setState(() {
                  _tappedMessageId = (_tappedMessageId == currentMessage.messageId) ? null : currentMessage.messageId;
                });
              },
              onLongPress: () {
                _showMessageOptions(currentMessage);
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMessageInput() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.0, vertical: 8.0),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        boxShadow: [
          BoxShadow(
            offset: const Offset(0, -1), blurRadius: 2, color: Colors.black.withOpacity(0.05),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            IconButton(icon: const Icon(Icons.add), onPressed: () {}),
            Expanded(
              child: TextField(
                controller: _messageController,
                decoration: const InputDecoration.collapsed(hintText: 'Nhập tin nhắn...'),
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            IconButton(
              icon: const Icon(Icons.send),
              onPressed: _sendMessage,
            ),
          ],
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final MessageModel message;
  final bool isMe;
  final bool showTimestampHeader;
  final bool isTapped;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.showTimestampHeader,
    required this.isTapped,
    required this.onTap,
    required this.onLongPress,
  });

  @override
  Widget build(BuildContext context) {
    final timestampString = TimeUtils.formatMessageTimestamp(message.createdAt);

    return Column(
      children: [
        // 1. Timestamp Header (chỉ hiển thị khi cần)
        if (showTimestampHeader)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16.0),
            child: Text(
              timestampString,
              style: TextStyle(color: Colors.grey[600], fontSize: 12),
            ),
          ),

        // 2. Bong bóng chat (được bọc trong GestureDetector)
        GestureDetector(
          onTap: onTap,
          onLongPress: onLongPress,
          child: Row(
            mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
            children: [
              Container(
                constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.7),
                margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 8),
                padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                decoration: BoxDecoration(
                  color: isMe ? Theme.of(context).primaryColor : Colors.grey[300],
                  borderRadius: BorderRadius.circular(20),
                ),

                child: Column(
                  crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                  children: [
                    // 1. Nội dung tin nhắn
                    Text(
                      message.text,
                      style: TextStyle(color: isMe ? Colors.white : Colors.black87),
                    ),

                    // 2. Hiển thị "Đã chỉnh sửa" nếu message.editedAt không null
                    if (message.editedAt != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'Đã chỉnh sửa',
                          style: TextStyle(
                            fontSize: 10,
                            fontStyle: FontStyle.italic,
                            // Dùng màu mờ hơn một chút
                            color: isMe ? Colors.white70 : Colors.black54,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),

        // 3. Timestamp khi nhấn vào (chỉ hiển thị khi isTapped = true)
        if (isTapped)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 2.0),
            child: Row(
              mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
              children: [
                Text(
                  timestampString,
                  style: TextStyle(color: Colors.grey[500], fontSize: 11),
                ),
              ],
            ),
          )
      ],
    );
  }
}