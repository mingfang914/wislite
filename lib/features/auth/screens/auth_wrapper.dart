import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/features/auth/screens/login_page.dart';
import 'package:wislite/features/auth/screens/auth_gate.dart';

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }
        if (snapshot.hasData) {
          return AuthGatePage(user: snapshot.data!);
        }
        // Nếu không có data (đã đăng xuất), về trang Login
        return const LoginPage();
      },
    );
  }
}