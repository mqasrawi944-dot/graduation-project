import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import 'home_screen.dart';
import 'verify_email_screen.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  static const Color splashBg = Color(0xFFEDECF4);

  @override
  void initState() {
    super.initState();
    _startAppFlow();
  }

  Future<void> _startAppFlow() async {
    await Future.delayed(const Duration(milliseconds: 900));

    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      _goTo(const HomeScreen());
      return;
    }

    try {
      await user.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;

      if (refreshedUser == null) {
        _goTo(const HomeScreen());
        return;
      }

      if (!refreshedUser.emailVerified) {
        _goTo(VerifyEmailScreen(email: refreshedUser.email ?? ''));
        return;
      }

      await _completePendingProfileIfNeeded(refreshedUser);
      _goTo(const HomeScreen());
    } catch (_) {
      _goTo(const HomeScreen());
    }
  }

  Future<void> _completePendingProfileIfNeeded(User user) async {
    final usersRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
    final pendingRef = FirebaseFirestore.instance.collection('pending_profiles').doc(user.uid);

    final userDoc = await usersRef.get();
    if (userDoc.exists) return;

    final pendingDoc = await pendingRef.get();
    if (!pendingDoc.exists) return;

    final data = pendingDoc.data() as Map<String, dynamic>;

    await usersRef.set({
      'userId': user.uid,
      'name': data['name'] ?? '',
      'email': data['email'] ?? user.email ?? '',
      'role': data['role'] ?? 'user',
      'createdAt': data['createdAt'] ?? Timestamp.now(),
      'verifiedAt': Timestamp.now(),
    });

    await pendingRef.delete();
  }

  void _goTo(Widget screen) {
    if (!mounted) return;

    Navigator.pushReplacement(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: splashBg,
      body: SafeArea(
        child: SizedBox.expand(
          child: Stack(
            children: [
              const Positioned.fill(
                child: ColoredBox(color: splashBg),
              ),
              Align(
                alignment: const Alignment(0, 0.03),
                child: Image.asset(
                  'assets/icon/icon_android12.png',
                  width: 320,
                  fit: BoxFit.contain,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}