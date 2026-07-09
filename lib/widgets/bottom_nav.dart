import 'package:flutter/material.dart';
import '../screens/register_screen.dart';

class BottomNav extends StatelessWidget {
  final bool isLoggedIn;

  const BottomNav({super.key, required this.isLoggedIn});

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      items: [
        const BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Home'),
        const BottomNavigationBarItem(icon: Icon(Icons.book_outlined), label: 'Bookings'),
        const BottomNavigationBarItem(icon: Icon(Icons.favorite_border), label: 'Favorites'),
        BottomNavigationBarItem(
          icon: Icon(isLoggedIn ? Icons.person_outline : Icons.app_registration),
          label: isLoggedIn ? 'Profile' : 'Register',
        ),
      ],
      onTap: (index) {
        if (index == 3 && !isLoggedIn) {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const RegisterScreen()),
          );
        }
      },
    );
  }
}