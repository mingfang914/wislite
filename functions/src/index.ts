import {
  onDocumentCreated,
  onDocumentUpdated,
  onDocumentDeleted,
  FirestoreEvent,
  Change,
  QueryDocumentSnapshot,
} from "firebase-functions/v2/firestore";
import {logger} from "firebase-functions/v2";
import * as admin from "firebase-admin";

admin.initializeApp();

const db = admin.firestore();
const messaging = admin.messaging();

// ======================================================
// =============== INTERFACES ============================
// ======================================================

interface UserData {
  username?: string;
  avatarUrl?: string;
  fcmTokens?: string[];
  unreadNotificationCount?: number;
}

interface PostData {
  userId?: string;
  content?: string;
}

interface CommentData {
  userId?: string; // Sửa: Dùng senderId cho nhất quán
  senderId?: string; // Sửa: Dùng senderId cho nhất quán
  content?: string;
  parentId?: string | null;
  postId?: string;
}

interface FriendStatusData {
  status?: string;
}

interface ReactionData {
  reaction: string; // "like", "love", "haha"...
}

interface MessageData {
  senderId: string;
  text: string;
}

interface ChatData {
  members: string[];
}

interface NotificationData {
  type: string;
  read: boolean;
  createdAt: FirebaseFirestore.Timestamp;
  fromUserId: string;
  fromUsername: string;
  fromAvatarUrl: string | null;
  recipientId: string; // Thêm
  postId?: string;
  postContentSnippet?: string;
  commentId?: string;
  commentContentSnippet?: string;
  chatId?: string; // Thêm
}

// ======================================================
// =============== HELPER FUNCTIONS =====================
// ======================================================

function logError(message: string, error?: any): null {
  logger.error(message, error);
  return null;
}

async function sendPushNotification(
  recipientId: string,
  payload: admin.messaging.MessagingPayload,
  options?: admin.messaging.MessagingOptions
): Promise<void> {
  // (Giữ nguyên hàm sendPushNotification của bạn, nó đã rất tốt)
  const userSnap = await db.collection("users").doc(recipientId).get();
  if (!userSnap.exists) {
    logger.warn(`[Push] Recipient ${recipientId} not found.`);
    return;
  }
  const userData = userSnap.data() as UserData;
  const tokens = userData.fcmTokens || [];
  if (tokens.length === 0) {
    logger.info(`[Push] No FCM tokens for ${recipientId}.`);
    return;
  }
  try {
    const message: admin.messaging.MulticastMessage = {
      tokens,
      notification: payload.notification,
      data: payload.data,
    };
    const response = await messaging.sendEachForMulticast(message);
    logger.info(`[PushV1] Sent to ${recipientId}: ${response.successCount} success`);
    const invalidTokens: string[] = [];
    response.responses.forEach((res, i) => {
      if (!res.success) invalidTokens.push(tokens[i]);
    });
    if (invalidTokens.length > 0) {
      await db.collection("users").doc(recipientId).update({
        fcmTokens: admin.firestore.FieldValue.arrayRemove(...invalidTokens),
      });
      logger.warn(`[PushV1] Removed ${invalidTokens.length} invalid tokens for ${recipientId}`);
    }
  } catch (err) {
    logError(`[PushV1] Failed to send notification to ${recipientId}`, err);
  }
}

/**
 * [MỚI] Xóa tất cả document trong một collection (dùng cho onPostDeleted)
 */
async function deleteCollection(
  collectionRef: FirebaseFirestore.CollectionReference,
  batchSize = 100
): Promise<void> {
  let query = collectionRef.limit(batchSize);
  // eslint-disable-next-line no-constant-condition
  while (true) {
    const snapshot = await query.get();
    if (snapshot.size === 0) {
      break;
    }
    const batch = db.batch();
    snapshot.docs.forEach((doc) => batch.delete(doc.ref));
    await batch.commit();
    if (snapshot.size < batchSize) {
      break;
    }
    query = collectionRef.limit(batchSize).startAfter(snapshot.docs[snapshot.size - 1]);
  }
}

// ======================================================
// =============== REACTION TRIGGER (SỬA) ===============
// ======================================================

// Map các loại reaction sang Emoji
const reactionEmojis: {[key: string]: string} = {
  "like": "👍",
  "love": "❤️",
  "haha": "😂",
  "wow": "😮",
  "sad": "😢",
  "angry": "😡",
};

/**
 * Trigger khi một reaction được TẠO MỚI.
 * (Đã sửa từ onLikeCreatedV2)
 */
export const onReactionCreatedV2 = onDocumentCreated(
  // Sửa 1: Đổi đường dẫn thành "reactions" và "reactorId"
  {document: "posts/{postId}/reactions/{reactorId}", region: "asia-southeast1"},
  async (
    event: FirestoreEvent<QueryDocumentSnapshot | undefined, { postId: string; reactorId: string }>
  ) => {
    const snapshot = event.data;
    if (!snapshot) return logger.warn("[ReactionV2] Snapshot data missing.");

    // Sửa 2: Đổi tên param
    const {postId, reactorId} = event.params;
    const reactionData = snapshot.data() as ReactionData;
    const reactionType = reactionData.reaction ?? "like"; // "like", "love", ...
    const emoji = reactionEmojis[reactionType] ?? "❤️"; // Lấy emoji

    logger.info(`[ReactionV2] New ${reactionType} on post ${postId} by ${reactorId}`);

    try {
      const postSnap = await db.collection("posts").doc(postId).get();
      if (!postSnap.exists) return logError(`[ReactionV2] Post ${postId} not found.`);

      const postData = postSnap.data() as PostData;
      const postOwnerId = postData.userId;
      if (!postOwnerId || reactorId === postOwnerId) { // Sửa 3: Đổi `likerId`
        return logger.info("[ReactionV2] Self-reaction or owner missing.");
      }

      const reactorSnap = await db.collection("users").doc(reactorId).get(); // Sửa 4
      if (!reactorSnap.exists) return logError(`[ReactionV2] Reactor ${reactorId} not found.`);
      const reactorData = reactorSnap.data() as UserData;
      const reactorUsername = reactorData.username ?? "Ai đó";

      const notificationRef = db.collection("users").doc(postOwnerId).collection("notifications").doc();
      const notificationData: NotificationData = {
        type: "reaction_post", // Sửa 5: Đổi type
        read: false,
        createdAt: admin.firestore.Timestamp.now(),
        fromUserId: reactorId,
        fromUsername: reactorUsername,
        fromAvatarUrl: reactorData.avatarUrl ?? null,
        postId: postId,
        postContentSnippet: postData.content?.substring(0, 50) ?? "",
        recipientId: postOwnerId,
      };

      const userRef = db.collection("users").doc(postOwnerId);
      await db.runTransaction(async (t) => {
        t.set(notificationRef, notificationData);
        t.update(userRef, {
          unreadNotificationCount: admin.firestore.FieldValue.increment(1),
        });
      });

      logger.info(`[ReactionV2] Notification created for ${postOwnerId}`);

      const payload: admin.messaging.MessagingPayload = {
        notification: {
          // Sửa 6: Thông báo động
          title: `${reactorUsername} đã thả ${emoji} bài viết của bạn`,
          body: postData.content?.substring(0, 50) ?? "Xem chi tiết bài viết",
        },
        data: {
          type: "reaction_post", // Sửa 7
          postId,
        },
      };

      await sendPushNotification(postOwnerId, payload);
      return null;
    } catch (error) {
      return logError("[ReactionV2] Error:", error);
    }
  }
);


// ======================================================
// =============== MESSAGE TRIGGER (MỚI) ================
// ======================================================

export const onMessageCreatedV2 = onDocumentCreated(
  {document: "chats/{chatId}/messages/{messageId}", region: "asia-southeast1"},
  async (
    event: FirestoreEvent<QueryDocumentSnapshot | undefined, { chatId: string; messageId: string }>
  ) => {
    const snapshot = event.data;
    if (!snapshot) return logger.warn("[MessageV2] Snapshot data missing.");

    const {chatId} = event.params;
    const messageData = snapshot.data() as MessageData;
    const senderId = messageData.senderId;

    if (!senderId) return logError("[MessageV2] Sender ID missing.");

    // 1. Bỏ qua tin nhắn AI
    if (chatId.startsWith("ai_chat_")) {
      return logger.info("[MessageV2] AI chat message. Ignoring.");
    }
    // Bỏ qua tin nhắn do chính AI gửi (nếu có)
    if (senderId === "gemini_ai_user_id") {
      return logger.info("[MessageV2] AI sender. Ignoring.");
    }

    logger.info(`[MessageV2] New message in chat ${chatId} by ${senderId}`);

    try {
      // 2. Lấy thông tin phòng chat (để lấy danh sách members)
      const chatSnap = await db.collection("chats").doc(chatId).get();
      if (!chatSnap.exists) return logError(`[MessageV2] Chat ${chatId} not found.`);
      const chatData = chatSnap.data() as ChatData;
      const members = chatData.members || [];

      // 3. Lấy thông tin người gửi
      const senderSnap = await db.collection("users").doc(senderId).get();
      if (!senderSnap.exists) return logError(`[MessageV2] Sender ${senderId} not found.`);
      const senderData = senderSnap.data() as UserData;
      const senderUsername = senderData.username ?? "Ai đó";

      // 4. Lọc ra danh sách người nhận (tất cả members TRỪ người gửi)
      const recipients = members.filter((id) => id !== senderId);
      if (recipients.length === 0) {
        return logger.info("[MessageV2] No recipients to notify.");
      }

      // 5. Tạo payload
      const payload: admin.messaging.MessagingPayload = {
        notification: {
          title: senderUsername,
          body: messageData.text?.substring(0, 50) ?? "Bạn có tin nhắn mới",
        },
        data: {
          type: "new_message",
          chatId, // Giúp client điều hướng
        },
      };

      // 6. Gửi thông báo và tạo notification doc cho TỪNG người nhận
      const promises: Promise<any>[] = [];
      for (const recipientId of recipients) {
        logger.info(`[MessageV2] Notifying ${recipientId}...`);

        // 6a. Tạo notification doc
        const notificationRef = db.collection("users").doc(recipientId).collection("notifications").doc();
        const notificationData: NotificationData = {
          type: "new_message",
          read: false,
          createdAt: admin.firestore.Timestamp.now(),
          fromUserId: senderId,
          fromUsername: senderUsername,
          fromAvatarUrl: senderData.avatarUrl ?? null,
          recipientId: recipientId,
          chatId: chatId,
          commentContentSnippet: messageData.text?.substring(0, 50) ?? "",
        };

        // 6b. Tăng unread count
        const userRef = db.collection("users").doc(recipientId);
        promises.push(
          db.runTransaction(async (t) => {
            t.set(notificationRef, notificationData);
            t.update(userRef, {
              unreadNotificationCount: admin.firestore.FieldValue.increment(1),
            });
          })
        );

        // 6c. Gửi push notification
        promises.push(sendPushNotification(recipientId, payload));
      }

      await Promise.all(promises);
      return logger.info(`[MessageV2] Notified ${recipients.length} users.`);
    } catch (error) {
      return logError("[MessageV2] Error:", error);
    }
  }
);

// ======================================================
// =============== POST DELETED (MỚI) ===================
// ======================================================

/**
 * [MỚI] Trigger khi một bài viết bị xóa.
 * Xóa đệ quy tất cả các subcollection.
 */
export const onPostDeletedV2 = onDocumentDeleted(
  {document: "posts/{postId}", region: "asia-southeast1"},
  async (
    event: FirestoreEvent<QueryDocumentSnapshot | undefined, { postId: string }>
  ) => {
      if (!event.data) {
            logger.warn("[DeletePostV2] Event data missing, cannot get ref.");
            return null; // Không thể làm gì nếu không có ref
          }
    const {postId} = event.params;
    // Lấy tham chiếu đến document vừa bị xóa
    const postRef = event.data.ref;

    logger.info(`[DeletePostV2] Deleting subcollections for post ${postId}`);

    try {
      // 1. Xóa collection 'reactions'
      const reactionsRef = postRef.collection("reactions");
      await deleteCollection(reactionsRef);
      logger.info(`[DeletePostV2] Deleted 'reactions' for ${postId}`);

      // 2. Xóa 'comments' VÀ 'comments/likes'
      const commentsRef = postRef.collection("comments");
      const commentsSnap = await commentsRef.get();
      if (commentsSnap.size === 0) {
        logger.info(`[DeletePostV2] No 'comments' to delete for ${postId}`);
        return null; // Xong
      }

      const deletePromises: Promise<any>[] = [];
      commentsSnap.forEach((commentDoc) => {
        // Xóa sub-sub-collection 'likes' của comment
        const likesRef = commentDoc.ref.collection("likes");
        deletePromises.push(deleteCollection(likesRef));

        // Xóa chính comment đó
        deletePromises.push(commentDoc.ref.delete());
      });

      await Promise.all(deletePromises);
      logger.info(`[DeletePostV2] Deleted ${commentsSnap.size} comments and their subcollections for ${postId}`);

      return null;
    } catch (error) {
      return logError(`[DeletePostV2] Error cleaning up ${postId}`, error);
    }
  }
);

// ======================================================
// =============== COMMENT TRIGGER ======================
// ======================================================

export const onCommentCreatedV2 = onDocumentCreated(
  {document: "posts/{postId}/comments/{commentId}", region: "asia-southeast1"},
  async (
    event: FirestoreEvent<QueryDocumentSnapshot | undefined, { postId: string; commentId: string }>
  ) => {
    const snapshot = event.data;
    if (!snapshot) return logger.warn("[CommentV2] Snapshot data missing.");

    const {postId, commentId} = event.params;
    const commentData = snapshot.data() as CommentData;
    const commenterId = commentData.userId;
    if (!commenterId) return logError("[CommentV2] Commenter ID missing.");
    logger.info(`[CommentV2] New comment ${commentId} on post ${postId} by ${commenterId}`);

    try {
      const commenterSnap = await db.collection("users").doc(commenterId).get();
      if (!commenterSnap.exists) return logError(`[CommentV2] Commenter ${commenterId} not found.`);
      const commenterData = commenterSnap.data() as UserData;
      const commenterUsername = commenterData.username ?? "Ai đó";

      let recipientId: string | null = null;
      let notificationType = "";
      const commentContentSnippet = commentData.content?.substring(0, 50) ?? "";

      if (commentData.parentId) {
        // Reply comment
        const parentSnap = await db
          .collection("posts")
          .doc(postId)
          .collection("comments")
          .doc(commentData.parentId)
          .get();
        if (!parentSnap.exists) return logError("[CommentV2] Parent comment not found.");
        const parentData = parentSnap.data() as CommentData;
        recipientId = parentData.userId ?? null;
        notificationType = "reply_comment";
      } else {
        // Root comment
        const postSnap = await db.collection("posts").doc(postId).get();
        if (!postSnap.exists) return logError("[CommentV2] Post not found.");
        const postData = postSnap.data() as PostData;
        recipientId = postData.userId ?? null;
        notificationType = "comment_post";
      }

      if (!recipientId || recipientId === commenterId) {
        return logger.info("[CommentV2] Self-interaction or recipient missing.");
      }

      const notificationRef = db.collection("users").doc(recipientId).collection("notifications").doc();
      const notificationData: NotificationData = {
        type: notificationType,
        read: false,
        createdAt: admin.firestore.Timestamp.now(),
        fromUserId: commenterId,
        fromUsername: commenterUsername,
        fromAvatarUrl: commenterData.avatarUrl ?? null,
        postId,
        commentId,
        commentContentSnippet,
        recipientId,
      };

      const userRef = db.collection("users").doc(recipientId);
      await db.runTransaction(async (t) => {
        t.set(notificationRef, notificationData);
        t.update(userRef, {
          unreadNotificationCount: admin.firestore.FieldValue.increment(1),
        });
      });

      const bodyText =
        notificationType === "reply_comment" ?
          `${commenterUsername} đã trả lời bình luận của bạn 💬` :
          `${commenterUsername} đã bình luận về bài viết của bạn 💭`;

      const payload: admin.messaging.MessagingPayload = {
        notification: {
          title: bodyText,
          body: commentContentSnippet,
        },
        data: {
          type: notificationType,
          postId,
        },
      };

      await sendPushNotification(recipientId, payload);
      return null;
    } catch (error) {
      return logError("[CommentV2] Error:", error);
    }
  }
);

// ======================================================
// =============== FRIEND REQUEST TRIGGER ===============
// ======================================================

export const onFriendStatusCreatedV2 = onDocumentCreated(
  {document: "users/{receiverId}/friends/{senderId}", region: "asia-southeast1"},
  async (
    event: FirestoreEvent<QueryDocumentSnapshot | undefined, { receiverId: string; senderId: string }>
  ) => {
    const snapshot = event.data;
    if (!snapshot) return logger.warn("[FriendRequestV2] Snapshot data missing.");

    const {receiverId, senderId} = event.params;
    const data = snapshot.data() as FriendStatusData;
    if (data.status !== "pending_received") {
      return logger.info(`[FriendRequestV2] Status '${data.status}'. Ignoring.`);
    }

    logger.info(`[FriendRequestV2] ${receiverId} received friend request from ${senderId}`);

    try {
      const senderSnap = await db.collection("users").doc(senderId).get();
      if (!senderSnap.exists) return logError(`[FriendRequestV2] Sender ${senderId} not found.`);
      const senderData = senderSnap.data() as UserData;
      const senderUsername = senderData.username ?? "Ai đó";

      const notificationRef = db.collection("users").doc(receiverId).collection("notifications").doc();
      const notificationData: NotificationData = {
        type: "friend_request",
        read: false,
        createdAt: admin.firestore.Timestamp.now(),
        fromUserId: senderId,
        fromUsername: senderUsername,
        fromAvatarUrl: senderData.avatarUrl ?? null,
        recipientId: receiverId,
      };

      const receiverRef = db.collection("users").doc(receiverId);
      await db.runTransaction(async (t) => {
        t.set(notificationRef, notificationData);
        t.update(receiverRef, {
          unreadNotificationCount: admin.firestore.FieldValue.increment(1),
        });
      });

      const payload: admin.messaging.MessagingPayload = {
        notification: {
          title: "📩 Lời mời kết bạn mới!",
          body: `${senderUsername} đã gửi cho bạn lời mời kết bạn.`,
        },
        data: {
          type: "friend_request",
          senderId,
        },
      };

      await sendPushNotification(receiverId, payload);
      return null;
    } catch (error) {
      return logError("[FriendRequestV2] Error:", error);
    }
  }
);

// ======================================================
// =============== FRIEND ACCEPT TRIGGER ================
// ======================================================

export const onFriendStatusUpdatedV2 = onDocumentUpdated(
  {document: "users/{userId}/friends/{otherUserId}", region: "asia-southeast1"},
  async (
    event: FirestoreEvent<Change<QueryDocumentSnapshot> | undefined, { userId: string; otherUserId: string }>
  ) => {
    const change = event.data;
    if (!change) return logger.warn("[AcceptFriendV2] Change data missing.");

    const {userId, otherUserId} = event.params;
    const beforeData = change.before.data() as FriendStatusData;
    const afterData = change.after.data() as FriendStatusData;

    if (beforeData.status !== "accepted" && afterData.status === "accepted") {
      logger.info(`[AcceptFriendV2] ${userId} accepted friend request from ${otherUserId}`);

      try {
        const acceptorSnap = await db.collection("users").doc(userId).get();
        if (!acceptorSnap.exists) return logError(`[AcceptFriendV2] ${userId} not found.`);
        const acceptorData = acceptorSnap.data() as UserData;
        const acceptorUsername = acceptorData.username ?? "Ai đó";

        const notificationRef = db.collection("users").doc(otherUserId).collection("notifications").doc();
        const notificationData: NotificationData = {
          type: "friend_accept",
          read: false,
          createdAt: admin.firestore.Timestamp.now(),
          fromUserId: userId,
          fromUsername: acceptorUsername,
          fromAvatarUrl: acceptorData.avatarUrl ?? null,
          recipientId: otherUserId,
        };

        const recipientRef = db.collection("users").doc(otherUserId);
        await db.runTransaction(async (t) => {
          t.set(notificationRef, notificationData);
          t.update(recipientRef, {
            unreadNotificationCount: admin.firestore.FieldValue.increment(1),
          });
        });

        const payload: admin.messaging.MessagingPayload = {
          notification: {
            title: "🎉 Kết bạn thành công!",
            body: `${acceptorUsername} đã chấp nhận lời mời kết bạn của bạn.`,
          },
          data: {
            type: "friend_accept",
          },
        };

        await sendPushNotification(otherUserId, payload);
        return null;
      } catch (error) {
        return logError("[AcceptFriendV2] Error:", error);
      }
    } else {
      logger.info("[AcceptFriendV2] Status change ignored.");
      return null;
    }
  }
);
