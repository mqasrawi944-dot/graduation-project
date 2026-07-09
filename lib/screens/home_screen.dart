import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'halls_screen.dart';
import 'planner_screen.dart';
import 'car_rental_screen.dart';
import 'register_screen.dart';
import 'my_bookings_screen.dart';
import 'saved_venues_screen.dart';
import 'profile_screen.dart';
import 'search_screen.dart';
import '../widgets/venue_card_horizontal.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int bottomIndex = 0;

  final categories = const [
    'Wedding Planner',
    'Halls',
    'Wedding Car Rental',
  ];

  Future<void> _openSavedOrLogin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const RegisterScreen(),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SavedVenuesScreen(),
      ),
    );
  }

  Future<void> _openBookingsOrLogin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const RegisterScreen(),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const MyBookingsScreen(),
      ),
    );
  }

  Future<void> _openProfileOrLogin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const RegisterScreen(),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const ProfileScreen(),
      ),
    );
  }

  Future<void> _openSearch() async {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const SearchScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentUser = FirebaseAuth.instance.currentUser;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFF5F2FF),
            Color(0xFFEAF6FF),
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Hallify'),
          actions: [
            IconButton(
              icon: const Icon(Icons.notifications_none),
              onPressed: () {},
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.symmetric(vertical: 16),
          children: [
            SizedBox(
              height: 48,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 16),
                itemCount: categories.length,
                itemBuilder: (context, index) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 12),
                    child: ChoiceChip(
                      label: Text(categories[index]),
                      selected: false,
                      onSelected: (_) {
                        if (index == 0) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PlannerScreen(),
                            ),
                          );
                        } else if (index == 1) {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const HallsScreen(),
                            ),
                          );
                        } else {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const CarRentalScreen(),
                            ),
                          );
                        }
                      },
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Popular'),
            _horizontalCards(),
            const SizedBox(height: 24),
            _sectionTitle(context, 'Deals'),
            _horizontalCards(),
          ],
        ),
        bottomNavigationBar: BottomNavigationBar(
          currentIndex: bottomIndex,
          onTap: (i) async {
            setState(() => bottomIndex = i);

            if (i == 1) {
              await _openSearch();
            }

            if (i == 2) {
              await _openSavedOrLogin();
            }

            if (i == 3) {
              await _openBookingsOrLogin();
            }

            if (i == 4) {
              await _openProfileOrLogin();
            }
          },
          items: [
            const BottomNavigationBarItem(
              icon: Icon(Icons.home),
              label: 'Home',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.search),
              label: 'Search',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.bookmark),
              label: 'Saved',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.event),
              label: 'Bookings',
            ),
            BottomNavigationBarItem(
              icon: Icon(
                currentUser == null ? Icons.person_outline : Icons.account_circle,
              ),
              label: currentUser == null ? 'Sign in' : 'Profile',
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(BuildContext context, String title) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Text(
        title,
        style: Theme.of(context).textTheme.headlineMedium,
      ),
    );
  }

  Widget _horizontalCards() {
    return SizedBox(
      height: 280,
      child: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('venues')
            .where('status', isEqualTo: 'approved')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('Error loading venues'));
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return const Center(child: Text('No venues available'));
          }

          final venues = snapshot.data!.docs;

          return ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16),
            itemCount: venues.length,
            itemBuilder: (context, index) {
              final venue = venues[index];
              final data = venue.data() as Map<String, dynamic>;

              return Padding(
                padding: const EdgeInsets.only(right: 12),
                child: VenueCardHorizontal(
                  imageUrl: data['image'] ?? '',
                  title: data['name'] ?? '',
                  location: data['location'] ?? '',
                  price: 'JOD ${data['price'] ?? ''}',
                  rating: 4.5,
                  latitude: (data['latitude'] as num?)?.toDouble() ?? 31.95,
                  longitude: (data['longitude'] as num?)?.toDouble() ?? 35.91,
                  venueId: venue.id,
                  ownerId: data['ownerId'] ?? '',
                  images: List<String>.from(data['images'] ?? []),
                  video: data['video'] ?? '',
                  mediaMode: data['mediaMode'] ?? 'local',
                  description: data['description'] ?? '',
                ),
              );
            },
          );
        },
      ),
    );
  }
}
