import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'firebase_options.dart';

import 'screens/login_screen.dart';
import 'screens/main_screen.dart';
import 'screens/admin/admin_main_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    print("APP_LOG: Firebase initialized successfully");
  } catch (e) {
    print("APP_LOG: Firebase Init Error: $e");
  }

  runApp(const CampusMartApp());
}

class CampusMartApp extends StatelessWidget {
  const CampusMartApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'CampusMart',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blue),
        useMaterial3: true,
      ),
      // Single root widget handles splash + auth routing
      home: const AppStartup(),
    );
  }
}

/// Handles the splash animation AND auth routing in one StatefulWidget.
/// This avoids Navigator.pushReplacement on the root route (which causes blank screens).
class AppStartup extends StatefulWidget {
  const AppStartup({super.key});

  @override
  State<AppStartup> createState() => _AppStartupState();
}

class _AppStartupState extends State<AppStartup> with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  late Animation<double> _fadeAnim;
  late Animation<double> _scaleAnim;

  bool _splashDone = false;
  bool _authResolved = false;
  User? _currentUser;

  StreamSubscription<User?>? _authSub;

  @override
  void initState() {
    super.initState();

    // Splash animation
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    _fadeAnim = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.easeIn),
    );
    _scaleAnim = Tween<double>(begin: 0.5, end: 1.0).animate(
      CurvedAnimation(parent: _animController, curve: Curves.elasticOut),
    );
    _animController.forward();

    // Hide splash after 3 seconds
    Timer(const Duration(seconds: 3), () {
      if (mounted) setState(() => _splashDone = true);
    });

    // Auth listener — resolves independently of splash timer
    _authSub = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (mounted) {
        setState(() {
          _currentUser = user;
          _authResolved = true;
        });
      }
    });
  }

  @override
  void dispose() {
    _animController.dispose();
    _authSub?.cancel();
    super.dispose();
  }

  Future<bool> _checkIfAdmin(String uid) async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .get()
          .timeout(const Duration(seconds: 10));
      return doc.exists && doc.get('isAdmin') == true;
    } catch (e) {
      print("APP_LOG: Admin check failed: $e");
      return false;
    }
  }

  Widget _buildAuthScreen() {
    if (!_authResolved) {
      return const _LoadingIndicator();
    }
    if (_currentUser == null) {
      return const LoginScreen();
    }
    return FutureBuilder<bool>(
      future: _checkIfAdmin(_currentUser!.uid),
      builder: (context, snap) {
        if (snap.connectionState == ConnectionState.waiting) {
          return const _LoadingIndicator();
        }
        if (snap.data == true) {
          return const AdminMainScreen();
        }
        return const MainScreen();
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Show splash screen until timer fires
    if (!_splashDone) {
      return Scaffold(
        body: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.blue.shade700,
                Colors.blue.shade400,
                Colors.lightBlue.shade300,
              ],
            ),
          ),
          child: Center(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: ScaleTransition(
                scale: _scaleAnim,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(30),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.2),
                            blurRadius: 20,
                            spreadRadius: 5,
                          ),
                        ],
                      ),
                      child: const Icon(Icons.school, size: 80, color: Colors.blue),
                    ),
                    const SizedBox(height: 30),
                    const Text(
                      'CampusMart',
                      style: TextStyle(
                        fontSize: 42,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        letterSpacing: 2,
                        shadows: [
                          Shadow(
                            color: Colors.black26,
                            offset: Offset(2, 2),
                            blurRadius: 4,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text(
                      'Your Campus Marketplace',
                      style: TextStyle(
                        fontSize: 18,
                        color: Colors.white,
                        fontWeight: FontWeight.w300,
                        letterSpacing: 1,
                      ),
                    ),
                    const SizedBox(height: 50),
                    const SizedBox(
                      width: 40,
                      height: 40,
                      child: CircularProgressIndicator(
                        valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                        strokeWidth: 3,
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Loading...',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Splash done — show auth screen with a smooth fade
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 500),
      child: _buildAuthScreen(),
    );
  }
}

class _LoadingIndicator extends StatelessWidget {
  const _LoadingIndicator();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(child: CircularProgressIndicator(color: Colors.blue)),
    );
  }
}