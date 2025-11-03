import 'package:cloud_firestore/cloud_firestore.dart';

// --- ĐỊNH NGHĨA ENUMS ---
/// Enum cho vai trò người dùng
enum UserRole { user, admin }

/// Enum cho trạng thái tài khoản
enum UserStatus { active, suspended, banned }
// --------------------------

class UserModel {
  final String uid;
  final String email;
  final String username;
  final String? description;
  final String? avatarUrl;
  final String? coverPhotoUrl;
  final String? locationName;
  final GeoPoint? locationGeoPoint;
  final Timestamp? createdAt;
  final List<String>? fcmTokens;
  final UserRole role;
  final UserStatus status;
  final int violationCount;
  final Timestamp? suspendedUntil;

  final String? banReason; // Lý do cấm/cảnh cáo

  UserModel({
    required this.uid,
    required this.email,
    required this.username,
    this.description,
    this.avatarUrl,
    this.coverPhotoUrl,
    this.locationName,
    this.locationGeoPoint,
    this.createdAt,
    this.fcmTokens,
    required this.role,
    required this.status,
    required this.violationCount,
    this.suspendedUntil,
    this.banReason,
  });

  // --- HÀM HELPER ĐỂ PARSE ENUMS TỪ STRING ---
  static UserRole _parseUserRole(String role) {
    switch (role) {
      case 'admin':
        return UserRole.admin;
      case 'user':
      default:
        return UserRole.user;
    }
  }

  static UserStatus _parseUserStatus(String status) {
    switch (status) {
      case 'suspended':
        return UserStatus.suspended;
      case 'banned':
        return UserStatus.banned;
      case 'active':
      default:
        return UserStatus.active;
    }
  }
  // ----------------------------------------

  // Factory constructor để tạo UserModel từ Firestore document
  factory UserModel.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return UserModel(
      uid: data['uid'] ?? doc.id,
      email: data['email'] ?? '',
      username: data['username'] ?? 'Người dùng Wis',
      description: data['description'],
      avatarUrl: data['avatarUrl'],
      coverPhotoUrl: data['coverPhotoUrl'],
      locationName: data['locationName'],
      locationGeoPoint: data['locationGeoPoint'],
      createdAt: data['createdAt'],
      fcmTokens: data['fcmTokens'] != null
          ? List<String>.from(data['fcmTokens'])
          : null,
      role: _parseUserRole(data['role'] ?? 'user'),
      status: _parseUserStatus(data['status'] ?? 'active'),
      violationCount: data['violationCount'] ?? 0,
      suspendedUntil: data['suspendedUntil'] as Timestamp?,
      banReason: data['banReason'], // Lấy lý do cấm
    );
  }

  // Hàm copyWith tiện lợi
  UserModel copyWith({
    String? uid,
    String? email,
    String? username,
    String? description,
    String? avatarUrl,
    String? coverPhotoUrl,
    String? locationName,
    GeoPoint? locationGeoPoint,
    Timestamp? createdAt,
    List<String>? fcmTokens,
    UserRole? role,
    UserStatus? status,
    int? violationCount,
    Timestamp? suspendedUntil,
    String? banReason, // Thêm vào copyWith
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      email: email ?? this.email,
      username: username ?? this.username,
      description: description ?? this.description,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      coverPhotoUrl: coverPhotoUrl ?? this.coverPhotoUrl,
      locationName: locationName ?? this.locationName,
      locationGeoPoint: locationGeoPoint ?? this.locationGeoPoint,
      createdAt: createdAt ?? this.createdAt,
      fcmTokens: fcmTokens ?? this.fcmTokens,
      role: role ?? this.role,
      status: status ?? this.status,
      violationCount: violationCount ?? this.violationCount,
      suspendedUntil: suspendedUntil ?? this.suspendedUntil,
      banReason: banReason ?? this.banReason,
    );
  }
}

