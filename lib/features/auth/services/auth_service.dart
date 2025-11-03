import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:wislite/common/models/user_model.dart';

class AuthException implements Exception {
  final String message;
  final UserModel? userModel;

  AuthException(this.message, {this.userModel});

  @override
  String toString() => message;
}

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;

  static const _scopes = [
    'https://www.googleapis.com/auth/userinfo.email',
    'https://www.googleapis.com/auth/userinfo.profile',
    'openid',
  ];

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<UserModel> checkUserStatus(User user) async {
    // Không cần kiểm tra user null nữa

    final docRef = _firestore.collection('users').doc(user.uid);
    final doc = await docRef.get();

    if (!doc.exists) {
      await signOut();
      throw AuthException("Lỗi đồng bộ dữ liệu. Tài khoản không tồn tại.");
    }

    final userModel = UserModel.fromFirestore(doc);

    // Kiểm tra trạng thái
    if (userModel.status != UserStatus.active) {
      throw AuthException(
        'Tài khoản của bạn đã bị ${userModel.status == UserStatus.banned ? "cấm" : "đình chỉ"}',
        userModel: userModel,
      );
    }

    return userModel;
  }

  Future<UserCredential?> signInWithGoogle() async {
    try {
      final signIn = GoogleSignIn.instance;
      await signIn.initialize(
        clientId: 'YOUR_ANDROID_CLIENT_ID.apps.googleusercontent.com',
        serverClientId: '21237640063-khh1j1oqaifpkqllf4gt148opqjobnr5.apps.googleusercontent.com',
      );
      final googleUser = await signIn.authenticate(scopeHint: _scopes);
      if (googleUser == null) return null;
      final googleAuth = await googleUser.authentication;
      final googleAuthorization = await googleUser.authorizationClient.authorizationForScopes(_scopes);
      if (googleAuthorization == null) throw Exception('Không thể lấy quyền truy cập từ Google.');
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuthorization.accessToken,
        idToken: googleAuth.idToken,
      );

      // Đăng nhập vào Firebase
      final userCredential = await _auth.signInWithCredential(credential);
      final user = userCredential.user;

      // Xử lý Firestore (Chỉ tạo nếu chưa tồn tại)
      if (user != null) {
        final docRef = _firestore.collection('users').doc(user.uid);
        final doc = await docRef.get();

        if (!doc.exists) {
          String? token = await _messaging.getToken();
          await docRef.set({
            'uid': user.uid,
            'email': user.email,
            'username': user.displayName,
            'avatarUrl': user.photoURL,
            'description' : 'Chưa có mô tả nào.',
            'createdAt': FieldValue.serverTimestamp(),
            'lastActive': FieldValue.serverTimestamp(),
            'fcmTokens': token != null ? FieldValue.arrayUnion([token]) : [],
            'role': 'user',
            'status': 'active',
            'violationCount': 0,
            'suspendedUntil': null,
            'banReason': null,
          });
        }
      }

      return userCredential;
    } catch (e) {
      print('🔥 Lỗi Google Sign-In: $e');
      if (e is AuthException) rethrow;
      return null;
    }
  }

  // --- ĐĂNG NHẬP BẰNG EMAIL/PASSWORD ---
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      UserCredential credential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return credential.user;

    } on FirebaseAuthException catch (e) {
      print('Lỗi đăng nhập Email: ${e.message}');
      rethrow;
    } catch (e) {
      print('Lỗi đăng nhập: $e');
      if (e is AuthException) rethrow;
      return null;
    }
  }

  // --- ĐĂNG KÝ BẰNG EMAIL/PASSWORD--
  Future<User?> signUpWithEmail(String email, String password, String username) async {
    try {
      UserCredential credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      User? user = credential.user;

      if (user != null) {
        await user.updateDisplayName(username);
        String? token = await _messaging.getToken();
        await _firestore.collection('users').doc(user.uid).set({
          'uid': user.uid,
          'username': username,
          'email': email,
          'avatarUrl': 'https://icons.iconarchive.com/icons/papirus-team/papirus-status/256/avatar-default-icon.png',
          'description': 'Chưa có mô tả nào.',
          'createdAt': Timestamp.now(),
          'fcmTokens': token != null ? FieldValue.arrayUnion([token]) : [],
          'role': 'user',
          'status': 'active',
          'violationCount': 0,
          'suspendedUntil': null,
          'banReason': null,
        });
      }
      return user;
    } on FirebaseAuthException catch (e) {
      print('Lỗi đăng ký Email: ${e.message}');
      return null;
    }
  }

  // --- ĐĂNG XUẤT ---
  Future<void> signOut() async {
    try {
      final String? userId = _auth.currentUser?.uid;
      if (userId == null) {
        await _auth.signOut();
        return;
      }
      final String? token = await _messaging.getToken();
      if (token != null) {
        print("Đang xóa FCM token khỏi Firestore cho user: $userId");
        final userRef = _firestore.collection('users').doc(userId);
        final doc = await userRef.get();
        if (doc.exists) {
          await userRef.update({
            'fcmTokens': FieldValue.arrayRemove([token])
          });
          print("Đã xóa FCM token.");
        }
      }
      await _auth.signOut();
      print("Đã đăng xuất khỏi FirebaseAuth.");
    } catch (e) {
      print("Lỗi trong quá trình signOut: $e");
      if (_auth.currentUser != null) {
        await _auth.signOut();
      }
    }
  }

  // --- CÀI ĐẶT PUSH NOTIFICATIONS ---
  Future<void> setupPushNotifications() async {
    NotificationSettings settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    if (settings.authorizationStatus == AuthorizationStatus.authorized) {
      print('User granted permission for notifications');
      await _updateAndListenToken();
    } else {
      print('User declined or has not accepted permission');
    }
  }

  Future<void> sendPasswordResetEmail(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (e) {
      rethrow;
    } catch (e) {
      print("Lỗi sendPasswordResetEmail: $e");
      throw Exception('Không thể gửi email. Vui lòng thử lại.');
    }
  }

  // --- CẬP NHẬT TOKEN ---
  Future<void> _updateAndListenToken() async {
    final userId = _auth.currentUser?.uid;
    if (userId == null) return;
    try {
      String? token = await _messaging.getToken();
      if (token != null) {
        final ref = _firestore.collection('users').doc(userId);
        final doc = await ref.get();
        if (doc.exists) {
          await ref.update({'fcmTokens': FieldValue.arrayUnion([token])});
          print("FCM token updated for existing user.");
        }

        _messaging.onTokenRefresh.listen((newToken) async {
          final currentUserId = _auth.currentUser?.uid;
          if (currentUserId != null) {
            await _firestore.collection('users').doc(currentUserId).set({
              'fcmTokens': FieldValue.arrayUnion([newToken])
            }, SetOptions(merge: true));
            print("FCM token refreshed.");
          }
        });
      }
    } catch (e) {
      print("FCM token error in AuthService: $e");
    }
  }
}