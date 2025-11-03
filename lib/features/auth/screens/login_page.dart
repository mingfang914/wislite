import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:wislite/features/auth/screens/register_page.dart';
import 'package:wislite/features/auth/services/auth_service.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();
  final AuthService _authService = AuthService();

  bool isLoading = false;
  bool isGoogleLoading = false;

  Future<void> _handleEmailLogin() async {
    if (!mounted) return;
    setState(() => isLoading = true);

    try {
      // Thử đăng nhập
      await _authService.signInWithEmail(
        emailController.text.trim(),
        passwordController.text.trim(),
      );

    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      String message = 'Đăng nhập thất bại. Vui lòng thử lại.';
      if (e.code == 'user-not-found' || e.code == 'wrong-password') {
        message = 'Sai email hoặc mật khẩu.';
      } else if (e.code == 'invalid-email') {
        message = 'Địa chỉ email không hợp lệ.';
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.redAccent,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Đã xảy ra lỗi: ${e.toString()}'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  Future<void> _handleGoogleSignIn() async {
    if (!mounted) return;
    setState(() => isGoogleLoading = true);

    try {
      await _authService.signInWithGoogle();

    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đăng nhập Google thất bại hoặc đã bị hủy.'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => isGoogleLoading = false);
      }
    }
  }

  @override
  void dispose() {
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  void _showForgotPasswordDialog() async {
    final bool? didSendEmail = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        // Gọi widget dialog mới, quản lý state của chính nó
        return _ForgotPasswordDialogWidget(
          authService: _authService,
        );
      },
    );

    // Xử lý SnackBar SAU KHI dialog đã đóng hoàn toàn
    if (didSendEmail == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đã gửi liên kết, vui lòng kiểm tra email!'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF4B6CB7), Color(0xFF182848)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 40),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.9),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 5),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Image.asset('assets/logo.png', width: 200, errorBuilder: (context, error, stackTrace) => const Icon(Icons.image, size: 80)),
                  const SizedBox(height: 12),
                  Text(
                    'Chào mừng trở lại',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextField(
                    controller: emailController,
                    decoration: InputDecoration(
                      labelText: 'Email',
                      prefixIcon: const Icon(Icons.email_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    keyboardType: TextInputType.emailAddress,
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    controller: passwordController,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Mật khẩu',
                      prefixIcon: const Icon(Icons.lock_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: isLoading || isGoogleLoading ? null : _showForgotPasswordDialog,
                        child: Text(
                          'Quên mật khẩu?',
                          style: TextStyle(color: Colors.black87.withOpacity(0.8)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: isLoading || isGoogleLoading ? null : _handleEmailLogin,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: const Color(0xFF4B6CB7),
                      ),
                      child: isLoading
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2.5,
                        ),
                      )
                          : const Text(
                        'Đăng nhập',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: <Widget>[
                      const Expanded(child: Divider()),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          "HOẶC",
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                      const Expanded(child: Divider()),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: isLoading || isGoogleLoading ? null : _handleGoogleSignIn,
                      style: ElevatedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        backgroundColor: Colors.white,
                        foregroundColor: Colors.black87,
                        side: BorderSide(color: Colors.grey.shade300),
                      ),
                      icon: isGoogleLoading
                          ? const SizedBox.shrink()
                          : Image.asset('assets/google_logo.png', height: 24.0, errorBuilder: (context, error, stackTrace) => const Icon(Icons.login)),
                      label: isGoogleLoading
                          ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.5),
                      )
                          : const Text(
                        'Đăng nhập với Google',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  TextButton(
                    onPressed: isLoading || isGoogleLoading
                        ? null
                        : () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const RegisterPage()),
                      );
                    },
                    child: const Text(
                      'Chưa có tài khoản? Đăng ký ngay',
                      style: TextStyle(color: Colors.black87),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ForgotPasswordDialogWidget extends StatefulWidget {
  final AuthService authService;
  const _ForgotPasswordDialogWidget({required this.authService});

  @override
  State<_ForgotPasswordDialogWidget> createState() => _ForgotPasswordDialogWidgetState();
}

class _ForgotPasswordDialogWidgetState extends State<_ForgotPasswordDialogWidget> {
  late final TextEditingController _emailResetController;
  String? _dialogError;
  bool _isDialogLoading = false;

  @override
  void initState() {
    super.initState();
    _emailResetController = TextEditingController();
  }

  @override
  void dispose() {
    _emailResetController.dispose();
    super.dispose();
  }

  /// Xử lý logic submit bên trong dialog
  Future<void> _handleSubmit() async {
    if (_isDialogLoading) return;

    setState(() {
      _isDialogLoading = true;
      _dialogError = null;
    });

    try {
      await widget.authService.sendPasswordResetEmail(_emailResetController.text);

      // Nếu thành công, pop(true)
      if (mounted) {
        Navigator.of(context).pop(true);
      }
    } on FirebaseAuthException catch (e) {
      // Nếu lỗi, chỉ cập nhật state của dialog
      setState(() {
        _isDialogLoading = false;
        if (e.code == 'user-not-found') {
          _dialogError = 'Không tìm thấy tài khoản với email này.';
        } else if (e.code == 'invalid-email') {
          _dialogError = 'Email không hợp lệ.';
        } else {
          _dialogError = 'Đã xảy ra lỗi. Thử lại sau.';
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Đặt lại mật khẩu'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Nhập email của bạn. Chúng tôi sẽ gửi một liên kết để đặt lại mật khẩu.',
            style: TextStyle(color: Colors.grey[700]),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _emailResetController,
            autofocus: true,
            decoration: const InputDecoration(
              labelText: 'Email',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            keyboardType: TextInputType.emailAddress,
          ),
          if (_dialogError != null)
            Padding(
              padding: const EdgeInsets.only(top: 8.0),
              child: Text(_dialogError!, style: const TextStyle(color: Colors.red)),
            ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: _isDialogLoading ? null : () => Navigator.of(context).pop(false),
          child: const Text('Hủy'),
        ),
        ElevatedButton(
          onPressed: _isDialogLoading ? null : _handleSubmit,
          child: _isDialogLoading
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
              : const Text('Gửi'),
        ),
      ],
    );
  }
}