import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';

import 'firebase_options.dart';
import 'screens/login_screen.dart';
import 'screens/register_screen.dart';
import 'screens/user_dashboard.dart';
import 'screens/splash_screen.dart'; // ⬅️ tambahkan ini
import 'screens/forgot_password_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Tourin App',

      // ✅ Tema putih–biru biar konsisten sama tampilan aplikasi
      theme: ThemeData(
        primaryColor: Colors.blue,
        scaffoldBackgroundColor: Colors.white,
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.blue,
        ),
        useMaterial3: true,
      ),

      /// ⬇️ Sekarang MULAI dari SplashScreen (route '/')
      initialRoute: '/',

      routes: {
        '/': (context) => const SplashScreen(),      // ⬅️ splash dulu
        '/login': (context) => const LoginScreen(),
        '/register': (context) => const RegisterScreen(),
        '/dashboard': (context) => const UserDashboard(),
        '/forgot-password': (context) => const ForgotPasswordScreen(),
      },
    );
  }
}
