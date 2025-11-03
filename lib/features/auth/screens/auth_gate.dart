import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/app/screens/main_layout.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/screens/banned_page.dart';
import 'package:wislite/features/auth/services/auth_service.dart';

class AuthGatePage extends StatefulWidget {
  final User user;
  const AuthGatePage({super.key, required this.user});

  @override
  State<AuthGatePage> createState() => _AuthGatePageState();
}

class _AuthGatePageState extends State<AuthGatePage> {
  late final Future<UserModel?> _statusFuture;

  @override
  void initState() {
    super.initState();
    _statusFuture = AuthService().checkUserStatus(widget.user);
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<UserModel?>(
      // Sử dụng Future đã được lưu trữ, không gọi hàm mới
      future: _statusFuture,
      builder: (context, snapshot) {
        // Đang kiểm tra...
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(
            body: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        // Kiểm tra thất bại (Bị cấm / Lỗi)
        if (snapshot.hasError) {
          final error = snapshot.error;
          // Kiểm tra xem có phải lỗi Bị cấm không
          if (error is AuthException && error.userModel != null) {
            // Hiển thị trang Bị cấm
            return BannedPage(userModel: error.userModel!);
          }

          // Nếu là lỗi khác (VD: mất mạng, user doc bị xóa)
          return Scaffold(
            body: Center(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text('Lỗi: ${error.toString()}', textAlign: TextAlign.center),
                    const SizedBox(height: 20),
                    ElevatedButton(
                      onPressed: () => AuthService().signOut(),
                      child: const Text('Quay lại Đăng nhập'),
                    )
                  ],
                ),
              ),
            ),
          );
        }

        // Kiểm tra thành công (Active)
        if (snapshot.hasData && snapshot.data != null) {
          // Người dùng 'active', cho vào MainLayout
          return const MainLayout();
        }

        return const Scaffold(
          body: Center(child: Text('Lỗi không xác định. Vui lòng khởi động lại.')),
        );
      },
    );
  }
}