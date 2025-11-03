import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/auth/services/auth_service.dart';
import 'package:wislite/features/chat/screens/chat_list_page.dart';
import 'package:wislite/features/friends/screens/friends_page.dart';
import 'package:wislite/features/home/screens/home_page.dart';
import 'package:wislite/features/profile/screens/profile_page.dart';
import 'package:wislite/features/post/screens/create_post_page.dart';
import 'package:wislite/features/notifications/providers/notification_provider.dart';
import 'package:wislite/features/notifications/screens/notification_page.dart';
import 'package:wislite/features/admin/screens/admin_dashboard_page.dart';
import 'package:wislite/common/models/user_model.dart';
import 'package:wislite/features/auth/widgets/banned_overlay.dart';
import 'package:wislite/features/trends/screens/trends_page.dart';
import 'package:wislite/features/others/about_page.dart';
// ----------------------------


class MainLayout extends StatefulWidget {
  const MainLayout({super.key});

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> with TickerProviderStateMixin {
  int _selectedIndex = 0;
  final String? currentUserId = FirebaseAuth.instance.currentUser?.uid;
  final AuthService _authService = AuthService();
  late final List<Widget> _pages;
  late final PageController _pageController;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: _selectedIndex);

    if (currentUserId == null) {
      _pages = [const Center(child: Text("Lỗi: Chưa đăng nhập"))];
    } else {
      _pages = [
        HomePage(),
        FriendsPage(),
        ChatPage(),
        ProfilePage(userId: currentUserId!),
      ];
      // Yêu cầu quyền và lắng nghe (AuthService lo)
      _authService.setupPushNotifications();
      // Chỉ lắng nghe (UI lo)
      _setupNotificationListeners();
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // (Các hàm _setupNotificationListeners, _handleNotificationNavigation,
  // _onItemTapped, _openCreatePostPage giữ nguyên)
  void _setupNotificationListeners() {
    FirebaseMessaging.onMessageOpenedApp.listen((RemoteMessage message) {
      if (mounted) _handleNotificationNavigation(message.data);
    });
    FirebaseMessaging.onMessage.listen((RemoteMessage message) {
      if (!mounted) return;
      if (message.notification != null) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(
              "${message.notification!.title ?? 'Thông báo'}\n${message.notification!.body ?? ''}"),
        ));
      }
    });
  }
  void _handleNotificationNavigation(Map<String, dynamic> data) {
    final type = data['type'];
    switch (type) {
      case 'friend_request': _onItemTapped(1); break;
      case 'new_message': _onItemTapped(2); break;
      default: _onItemTapped(0);
    }
  }
  void _onItemTapped(int index) {
    setState(() => _selectedIndex = index);
    _pageController.animateToPage(index,
        duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
  }
  void _openCreatePostPage() {
    Navigator.push(
        context, MaterialPageRoute(builder: (_) => const CreatePostPage()));
  }

  @override
  Widget build(BuildContext context) {
    // --- THAY ĐỔI (1/3): Lắng nghe UserDataProvider ---
    final currentUserModel = context.watch<UserDataProvider>().currentUserModel;
    // ---------------------------------------------

    final unreadCount =
    context.select((NotificationProvider n) => n.unreadCount);
    final primaryBlue = const Color(0xFF1877F2);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // --- THAY ĐỔI (2/3): Bọc Scaffold trong Stack ---
    return Stack(
      children: [
        Scaffold(
          extendBody: true,
          // Truyền currentUserModel vào drawer
          drawer: _buildSideDrawer(context, currentUserModel),
          appBar: AppBar(
            elevation: 1.0,
            backgroundColor: Colors.white.withOpacity(0.95),
            centerTitle: true,
            leading: Builder(
              builder: (context) => IconButton(
                icon: const Icon(Icons.settings, color: Colors.black87),
                onPressed: () => Scaffold.of(context).openDrawer(),
              ),
            ),
            title: Image.asset(
              'assets/logo.png',
              height: 38,
              errorBuilder: (_, __, ___) => const Text(
                'WisLite',
                style: TextStyle(
                    color: Colors.black87, fontWeight: FontWeight.w600),
              ),
            ),
            actions: [
              IconButton(
                icon: Badge(
                  label: Text(unreadCount.toString()),
                  isLabelVisible: unreadCount > 0,
                  child: const Icon(Icons.notifications_none_outlined,
                      color: Colors.black87),
                ),
                tooltip: 'Thông báo',
                onPressed: () {
                  Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const NotificationPage()));
                },
              ),
              const SizedBox(width: 6),
            ],
          ),
          body: PageView.builder(
            controller: _pageController,
            itemCount: _pages.length,
            physics: const BouncingScrollPhysics(),
            onPageChanged: (index) {
              setState(() => _selectedIndex = index);
            },
            itemBuilder: (_, i) => AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              transitionBuilder: (child, anim) => FadeTransition(
                opacity: anim,
                child: SlideTransition(
                  position: Tween<Offset>(
                      begin: const Offset(0.05, 0), end: Offset.zero)
                      .animate(anim),
                  child: child,
                ),
              ),
              child: _pages[i],
            ),
          ),
          floatingActionButton: Container(
            // ... (FAB giữ nguyên)
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient:
              LinearGradient(colors: [primaryBlue, Colors.blueAccent.shade400]),
              boxShadow: [
                BoxShadow(
                  color: primaryBlue.withOpacity(0.4),
                  blurRadius: 10,
                  spreadRadius: 2,
                ),
              ],
            ),
            child: FloatingActionButton(
              onPressed: _openCreatePostPage,
              backgroundColor: Colors.transparent,
              elevation: 0,
              shape: const CircleBorder(),
              child: const Icon(Icons.add, color: Colors.white, size: 28),
            ),
          ),
          floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
          bottomNavigationBar: _buildModernBottomBar(primaryBlue, isDark),
        ),

        // --- THAY ĐỔI (3/3): Thêm Overlay có điều kiện ---
        // Nếu user đã tải xong VÀ status không phải là 'active'
        if (currentUserModel != null && currentUserModel.status != UserStatus.active)
          BannedOverlay(userModel: currentUserModel),
        // ---------------------------------------------
      ],
    );
  }

  // (Hàm _buildModernBottomBar và _buildAnimatedNavItem giữ nguyên)
  Widget _buildModernBottomBar(Color primaryBlue, bool isDark) {
    return ClipRRect(
      borderRadius: const BorderRadius.only(
        topLeft: Radius.circular(28),
        topRight: Radius.circular(28),
      ),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
        child: Container(
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.9),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.07),
                blurRadius: 10,
                offset: const Offset(0, -3),
              ),
            ],
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding:
              const EdgeInsets.symmetric(horizontal: 24.0, vertical: 8.0),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _buildAnimatedNavItem(
                      Icons.home_outlined, Icons.home, 0, "Trang chủ", primaryBlue),
                  _buildAnimatedNavItem(Icons.group_outlined, Icons.group, 1,
                      "Bạn bè", primaryBlue),
                  const SizedBox(width: 48),
                  _buildAnimatedNavItem(Icons.chat_bubble_outline,
                      Icons.chat_bubble, 2, "Chat", primaryBlue),
                  _buildAnimatedNavItem(Icons.person_outline, Icons.person, 3,
                      "Cá nhân", primaryBlue),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
  Widget _buildAnimatedNavItem(
      IconData icon, IconData selectedIcon, int index, String label, Color color) {
    final bool isSelected = _selectedIndex == index;
    return GestureDetector(
      onTap: () => _onItemTapped(index),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.12) : Colors.transparent,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(isSelected ? selectedIcon : icon,
                color: isSelected ? color : Colors.grey[600], size: 26),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w400,
                color: isSelected ? color : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
  // --- CẬP NHẬT Drawer để nhận currentUserModel ---
  Drawer _buildSideDrawer(BuildContext context, UserModel? currentUserModel) {
    return Drawer(
      child: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            ListTile(
              leading: const Icon(Icons.trending_up, color: Colors.blueAccent),
              title: const Text("Xu hướng"),
              onTap: () {
                Navigator.pop(context); // Đóng drawer
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const TrendsPage()),
                );
              },
            ),

            ListTile(
              leading: const Icon(Icons.info_outline, color: Colors.blueAccent),
              title: const Text("Giới thiệu & Chính sách"),
              onTap: () {
                Navigator.pop(context); // Đóng drawer
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const AboutPage()),
                );
              },
            ),

            const Divider(),

            if (currentUserModel != null && currentUserModel.role == UserRole.admin)
              ListTile(
                leading: const Icon(Icons.admin_panel_settings, color: Colors.teal),
                title: const Text("Bảng điều khiển Admin"),
                onTap: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AdminDashboardPage()),
                  );
                },
              ),
            // -----------------------------

            ListTile(
              leading: const Icon(Icons.logout, color: Colors.redAccent),
              title: const Text("Đăng xuất"),
              onTap: () async {
                await _authService.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }
}