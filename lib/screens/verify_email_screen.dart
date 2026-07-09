import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import 'home_screen.dart';
import 'register_screen.dart';

class VerifyEmailScreen extends StatefulWidget {
  final String email;

  const VerifyEmailScreen({
    super.key,
    required this.email,
  });

  @override
  State<VerifyEmailScreen> createState() => _VerifyEmailScreenState();
}

class _VerifyEmailScreenState extends State<VerifyEmailScreen> {
  static const Color splashBg = Color(0xFFEDECF4);
  static const Color splashText = Color(0xFF23478F);

  bool isChecking = false;
  bool isSending = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _silentAutoCheck();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _completeAccountAndRoute(User user) async {
    final pendingRef = FirebaseFirestore.instance
        .collection('pending_profiles')
        .doc(user.uid);
    final userRef = FirebaseFirestore.instance.collection('users').doc(user.uid);

    final pendingDoc = await pendingRef.get();

    if (pendingDoc.exists) {
      final data = pendingDoc.data() as Map<String, dynamic>;
      await userRef.set({
        'userId': user.uid,
        'name': data['name'] ?? '',
        'email': data['email'] ?? user.email ?? '',
        'role': data['role'] ?? 'user',
        'createdAt': data['createdAt'] ?? Timestamp.now(),
        'verifiedAt': Timestamp.now(),
      }, SetOptions(merge: true));

      await pendingRef.delete();
    }

    final userDoc = await userRef.get();
    if (!userDoc.exists) {
      throw Exception('Verified user data could not be found');
    }

    _timer?.cancel();

    if (!mounted) return;

    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const HomeScreen()),
          (route) => false,
    );
  }

  Future<void> _silentAutoCheck() async {
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      await user.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;
      if (refreshedUser == null) return;

      if (refreshedUser.emailVerified) {
        await _completeAccountAndRoute(refreshedUser);
      }
    } catch (_) {
      // Silent auto-check.
    }
  }

  Future<void> _checkVerification() async {
    try {
      setState(() => isChecking = true);

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No user session found');
      }

      await user.reload();
      final refreshedUser = FirebaseAuth.instance.currentUser;
      if (refreshedUser == null) {
        throw Exception('No user session found');
      }

      if (!refreshedUser.emailVerified) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Your email is not verified yet')),
        );
        return;
      }

      await _completeAccountAndRoute(refreshedUser);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Verification check failed: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isChecking = false);
      }
    }
  }

  Future<void> _resendVerificationEmail() async {
    try {
      setState(() => isSending = true);

      final user = FirebaseAuth.instance.currentUser;
      if (user == null) {
        throw Exception('No user session found');
      }

      await user.sendEmailVerification();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Verification email sent again')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to resend email: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isSending = false);
      }
    }
  }

  Future<void> _openMailApp() async {
    final Uri gmailWeb = Uri.parse('https://mail.google.com/');
    final Uri mailto = Uri(scheme: 'mailto');

    try {
      if (await canLaunchUrl(gmailWeb)) {
        await launchUrl(gmailWeb, mode: LaunchMode.externalApplication);
        return;
      }

      if (await canLaunchUrl(mailto)) {
        await launchUrl(mailto, mode: LaunchMode.externalApplication);
        return;
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open an email app on this device'),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to open email app: $e')),
      );
    }
  }

  Future<void> _backToLogin() async {
    _timer?.cancel();
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const RegisterScreen()),
          (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: splashBg,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const SizedBox(height: 80),
                const Text(
                  'HALLIFY',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1.5,
                    color: splashText,
                  ),
                ),
                const SizedBox(height: 28),
                Text(
                  'We sent a verification link to:\n${widget.email}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    color: Color(0xFF23478F),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 20),
                const Text(
                  '1) Open your email inbox\n'
                      '2) Open the message from Firebase\n'
                      '3) Tap the verification link\n'
                      '4) Come back here and the app will check automatically every few seconds\n'
                      '5) You can also press the button below manually',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Color(0xFF4A5F8F),
                    height: 1.5,
                  ),
                ),
                const SizedBox(height: 20),
                const Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.sync, size: 18, color: splashText),
                    SizedBox(width: 8),
                    Flexible(
                      child: Text(
                        'Auto-check is active every 5 seconds',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: splashText),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _openMailApp,
                    icon: const Icon(Icons.open_in_new),
                    label: const Text('Open Mail App'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: isChecking ? null : _checkVerification,
                    icon: const Icon(Icons.verified),
                    label: isChecking
                        ? const Text('Checking...')
                        : const Text('I Verified My Email'),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: isSending ? null : _resendVerificationEmail,
                    icon: const Icon(Icons.send),
                    label: isSending
                        ? const Text('Sending...')
                        : const Text('Resend Verification Email'),
                  ),
                ),
                const SizedBox(height: 12),
                TextButton(
                  onPressed: _backToLogin,
                  child: const Text('Back to Login'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
