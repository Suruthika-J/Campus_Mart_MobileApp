import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'signup_screen.dart';
import 'main_screen.dart';
import 'admin/admin_main_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoading = false;
  bool _isAdminLogin = false;
  // Step 1: Password visibility state (default hidden)
  bool _isPasswordVisible = false;

  Future<void> _login() async {
    if (_emailController.text.isEmpty || _passwordController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter email and password'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    setState(() {
      _isLoading = true;
    });

    try {
      // Authenticate with Firebase
      UserCredential userCredential = await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );

      // Check if user is admin
      DocumentSnapshot userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(userCredential.user!.uid)
          .get();

      bool isAdmin = false;
      if (userDoc.exists) {
        isAdmin = userDoc.get('isAdmin') == true;
      }

      // Navigate based on user role
      if (mounted) {
        if (isAdmin && _isAdminLogin) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const AdminMainScreen()),
          );
        } else if (!isAdmin && !_isAdminLogin) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(builder: (context) => const MainScreen()),
          );
        } else if (isAdmin && !_isAdminLogin) {
          // Admin trying to login as regular user
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Please use Admin Login'),
              backgroundColor: Colors.orange,
            ),
          );
          await FirebaseAuth.instance.signOut();
        } else {
          // Regular user trying admin login
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('You do not have admin privileges'),
              backgroundColor: Colors.red,
            ),
          );
          await FirebaseAuth.instance.signOut();
        }
      }
    } on FirebaseAuthException catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.message ?? 'Login failed'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight,
                ),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.all(24.0),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Spacer(),
                        Icon(
                          _isAdminLogin ? Icons.admin_panel_settings : Icons.school,
                          size: 80,
                          color: _isAdminLogin ? Colors.deepPurple : Colors.blue,
                        ),
                        const SizedBox(height: 16),
                        Text(
                          _isAdminLogin ? 'Admin Portal' : 'CampusMart',
                          style: TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: _isAdminLogin ? Colors.deepPurple : Colors.blue,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          _isAdminLogin
                              ? 'Administrator Access Only'
                              : 'Your Campus Marketplace',
                          style: const TextStyle(fontSize: 16, color: Colors.grey),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 48),

                        TextField(
                          controller: _emailController,
                          keyboardType: TextInputType.emailAddress,
                          decoration: InputDecoration(
                            labelText: _isAdminLogin ? 'Admin Email' : 'University Email',
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.email),
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Step 2: Updated password field with eye icon
                        TextField(
                          controller: _passwordController,
                          // Step 2a: Toggle obscureText based on _isPasswordVisible
                          obscureText: !_isPasswordVisible,
                          decoration: InputDecoration(
                            labelText: 'Password',
                            border: const OutlineInputBorder(),
                            prefixIcon: const Icon(Icons.lock),
                            // Step 2b: Add suffixIcon with IconButton to toggle visibility
                            suffixIcon: IconButton(
                              icon: Icon(
                                // Step 2c: Show correct icon based on visibility state
                                _isPasswordVisible
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                              onPressed: () {
                                // Step 2d: Toggle _isPasswordVisible using setState
                                setState(() {
                                  _isPasswordVisible = !_isPasswordVisible;
                                });
                              },
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),

                        ElevatedButton(
                          onPressed: _isLoading ? null : _login,
                          style: ElevatedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            backgroundColor: _isAdminLogin ? Colors.deepPurple : Colors.blue,
                            foregroundColor: Colors.white,
                          ),
                          child: _isLoading
                              ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                              color: Colors.white,
                              strokeWidth: 2,
                            ),
                          )
                              : Text(
                            _isAdminLogin ? 'Admin Login' : 'Login',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),

                        if (!_isAdminLogin) ...[
                          const SizedBox(height: 16),
                          TextButton(
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const SignupScreen(),
                                ),
                              );
                            },
                            child: const Text(
                              "Don't have an account? Sign up",
                              style: TextStyle(color: Colors.blue),
                            ),
                          ),
                        ],

                        const Spacer(),
                        const Divider(),
                        const SizedBox(height: 8),

                        TextButton.icon(
                          onPressed: () {
                            setState(() {
                              _isAdminLogin = !_isAdminLogin;
                              _emailController.clear();
                              _passwordController.clear();
                              // Reset password visibility when switching login mode
                              _isPasswordVisible = false;
                            });
                          },
                          icon: Icon(
                            _isAdminLogin ? Icons.person : Icons.admin_panel_settings,
                            size: 20,
                          ),
                          label: Text(
                            _isAdminLogin ? 'Switch to User Login' : 'Admin Login',
                            style: const TextStyle(fontSize: 14),
                          ),
                          style: TextButton.styleFrom(
                            foregroundColor:
                            _isAdminLogin ? Colors.blue : Colors.deepPurple,
                          ),
                        ),
                        const SizedBox(height: 16),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}