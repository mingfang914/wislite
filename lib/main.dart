import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:wislite/features/friends/providers/friends_provider.dart';
import 'package:wislite/features/search/providers/search_provider.dart';
import 'firebase_options.dart';
import 'package:wislite/features/auth/screens/auth_wrapper.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:wislite/common/utils/time_utils.dart';
import 'package:provider/provider.dart';
import 'package:wislite/features/auth/providers/user_data_provider.dart';
import 'package:wislite/features/chat/providers/chat_provider.dart';
import 'package:wislite/features/notifications/providers/notification_provider.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:wislite/features/trends/providers/trends_provider.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:flutter/foundation.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeDateFormatting('vi_VN', null);
  await dotenv.load(fileName: ".env");
  TimeUtils.initializeTimeago();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  // if (kDebugMode) {
  //   // (A) Nếu đang ở chế độ DEBUG
  //   print("App Check: Đang chạy ở chế độ DEBUG.");
  //   // Kích hoạt nhà cung cấp DEBUG
  //   await FirebaseAppCheck.instance.activate(
  //     androidProvider: AndroidProvider.debug,
  //     appleProvider: AppleProvider.debug,
  //   );
  //   // Lấy debug token
  //   final debugToken = await FirebaseAppCheck.instance.getToken(true);
  //   print("App Check: SAO CHÉP DEBUG TOKEN NÀY VÀ DÁN VÀO FIREBASE CONSOLE:");
  //   print(debugToken);
  // } else {
  //   // (B) Nếu là BẢN RELEASE (khi bạn build .apk)
  //   print("App Check: Đang chạy ở chế độ RELEASE.");
  //   await FirebaseAppCheck.instance.activate(
  //     androidProvider: AndroidProvider.playIntegrity,
  //     appleProvider: AppleProvider.appAttest,
  //   );
  // }

  Future<void> _requestNotificationPermissions() async {
    FirebaseMessaging messaging = FirebaseMessaging.instance;
    NotificationSettings settings = await messaging.requestPermission(
      alert: true,
      announcement: false,
      badge: true,
      carPlay: false,
      criticalAlert: false,
      provisional: false,
      sound: true,
    );
    print('User granted permission: ${settings.authorizationStatus}');
  }
  runApp(
    MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => UserDataProvider()),
        ChangeNotifierProvider(create: (_) => ChatProvider()),
        ChangeNotifierProvider(create: (_) => SearchProvider()),
        ChangeNotifierProvider(create: (_) => FriendsProvider()),
        ChangeNotifierProvider(create: (_) => NotificationProvider()),
        ChangeNotifierProvider(create: (_) => TrendsProvider()),
      ],
      child: const MyApp(),
    ),
  );}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wis App',
      theme: ThemeData(
        primarySwatch: Colors.blue,
      ),
      home: const AuthWrapper(),
    );
  }
}