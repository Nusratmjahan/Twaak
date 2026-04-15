import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:flutter/foundation.dart';
import 'package:myskinapp/features/home/signup.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _auth = FirebaseAuth.instance;
  final _formKey = GlobalKey<FormState>();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();
  bool loading = false;

  // 🔐 Sign In Function
  Future<void> signIn() async {
    if (_formKey.currentState!.validate()) {
      setState(() => loading = true);
      try {
        await _auth.signInWithEmailAndPassword(
          email: emailController.text.trim(),
          password: passwordController.text.trim(),
        );

        // Firebase Auth login successful - fetch role from Firestore
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Login successful!')),
        );

        if (mounted) {
          // Read role directly from Firestore before navigation
          String? role;
          try {
            final uid = _auth.currentUser?.uid;
            if (uid != null) {
              final snap = await FirebaseFirestore.instance
                  .collection('users')
                  .doc(uid)
                  .get();
              role = snap.data()?['role'] as String?;

              debugPrint('User role loaded: $role'); // Debug log
            }
          } catch (e) {
            debugPrint('Error loading role: $e'); // Debug log
          }

          // Navigate based on role
          String dest;
          if (role == 'doctor') {
            dest = '/doctor';
          } else if (role == 'admin') {
            dest = '/admin';
          } else {
            dest = '/home';
          }

          debugPrint('Navigating to: $dest'); // Debug log
          context.go(dest);
        }
      } on FirebaseAuthException catch (e) {
        String errorMessage;
        if (e.code == 'user-not-found') {
          errorMessage = 'Invalid user. Please sign up first.';
        } else if (e.code == 'wrong-password') {
          errorMessage = 'Wrong password. Try again.';
        } else {
          errorMessage = e.message ?? 'Login failed.';
        }

        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(errorMessage)));
      } finally {
        if (mounted) setState(() => loading = false);
      }
    }
  }

  /// Sign in using Google (supports web + mobile)
  Future<void> signInWithGoogle() async {
    setState(() => loading = true);
    try {
      if (kIsWeb) {
        // Web uses popup
        final provider = GoogleAuthProvider();
        final result = await _auth.signInWithPopup(provider);
        debugPrint('Google sign-in (web) success: ${result.user?.uid}');
      } else {
        final google = GoogleSignIn();
        final account = await google.signIn();
        if (account == null) {
          // user cancelled
          return;
        }
        final auth = await account.authentication;
        final credential = GoogleAuthProvider.credential(
          accessToken: auth.accessToken,
          idToken: auth.idToken,
        );
        final result = await _auth.signInWithCredential(credential);
        debugPrint('Google sign-in success: ${result.user?.uid}');
      }

      // After signing in via Google, ensure we fetch role and navigate
      if (mounted) {
        String? role;
        try {
          final uid = _auth.currentUser?.uid;
          if (uid != null) {
            final snap = await FirebaseFirestore.instance
                .collection('users')
                .doc(uid)
                .get();
            role = snap.data()?['role'] as String?;
          }
        } catch (e) {
          debugPrint('Error loading role after Google sign-in: $e');
        }

        String dest;
        if (role == 'doctor') {
          dest = '/doctor';
        } else if (role == 'admin') {
          dest = '/admin';
        } else {
          dest = '/home';
        }
        context.go(dest);
      }
    } on FirebaseAuthException catch (e) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message ?? 'Login failed')));
    } catch (e) {
      debugPrint('Google sign-in error: $e');
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Google sign-in failed')));
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  // � Build UI
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Sign In')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              TextFormField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email'),
                validator: (value) =>
                    value!.isEmpty ? 'Enter your email' : null,
              ),
              const SizedBox(height: 12),
              TextFormField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Password'),
                validator: (value) =>
                    value!.isEmpty ? 'Enter your password' : null,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: loading ? null : signIn,
                child: loading
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('Sign In'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                icon: const Icon(Icons.login),
                label: const Text('Sign in with Google'),
                onPressed: loading ? null : signInWithGoogle,
              ),
              const SizedBox(height: 20),
              TextButton(
                onPressed: () {
                  // Navigate to an in-app SignUp screen (keeps back navigation)
                  Navigator.push<void>(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => const SignUpScreen(),
                    ),
                  );
                },
                child: const Text("Don't have an account? Sign Up"),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
