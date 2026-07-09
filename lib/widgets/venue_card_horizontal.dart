import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../screens/register_screen.dart';
import '../screens/venue_details_screen.dart';

class VenueCardHorizontal extends StatelessWidget {
  final String imageUrl;
  final String title;
  final String location;
  final String price;
  final double rating;
  final double latitude;
  final double longitude;

  final String venueId;
  final String ownerId;

  final List<String> images;
  final String video;
  final String mediaMode;
  final String description;

  const VenueCardHorizontal({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.location,
    required this.price,
    required this.rating,
    required this.latitude,
    required this.longitude,
    required this.venueId,
    required this.ownerId,
    required this.images,
    required this.video,
    required this.mediaMode,
    required this.description,
  });

  Widget _buildVenueImage() {
    if (imageUrl.isEmpty) {
      return Container(
        color: Colors.grey.shade300,
        child: const Center(
          child: Icon(Icons.image_not_supported, size: 40),
        ),
      );
    }

    if (imageUrl.startsWith('http')) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade300,
            child: const Center(
              child: Icon(Icons.broken_image, size: 40),
            ),
          );
        },
      );
    }

    return Image.file(
      File(imageUrl),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: Colors.grey.shade300,
          child: const Center(
            child: Icon(Icons.broken_image, size: 40),
          ),
        );
      },
    );
  }

  Future<void> _toggleSave(BuildContext context, bool isSaved) async {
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

    final savedRef = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('saved_venues')
        .doc(venueId);

    if (isSaved) {
      await savedRef.delete();
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Removed from saved venues')),
        );
      }
    } else {
      await savedRef.set({
        'venueId': venueId,
        'ownerId': ownerId,
        'title': title,
        'location': location,
        'price': price,
        'rating': rating,
        'latitude': latitude,
        'longitude': longitude,
        'imageUrl': imageUrl,
        'images': images,
        'video': video,
        'mediaMode': mediaMode,
        'description': description,
        'savedAt': Timestamp.now(),
      });
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venue saved successfully')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    final savedDocStream = user == null
        ? null
        : FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('saved_venues')
        .doc(venueId)
        .snapshots();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: savedDocStream,
      builder: (context, snapshot) {
        final isSaved = snapshot.data?.exists ?? false;

        return InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => VenueDetailsScreen(
                  imageUrl: imageUrl,
                  title: title,
                  location: location,
                  price: price,
                  rating: rating,
                  latitude: latitude,
                  longitude: longitude,
                  venueId: venueId,
                  ownerId: ownerId,
                  images: images,
                  video: video,
                  mediaMode: mediaMode,
                  description: description,
                ),
              ),
            );
          },
          child: Container(
            width: 300,
            margin: const EdgeInsets.only(right: 16, top: 12, bottom: 12),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20),
            ),
            clipBehavior: Clip.antiAlias,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Stack(
                  children: [
                    SizedBox(
                      height: 140,
                      width: double.infinity,
                      child: _buildVenueImage(),
                    ),
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Material(
                        color: Colors.white.withOpacity(0.90),
                        shape: const CircleBorder(),
                        child: IconButton(
                          icon: Icon(
                            isSaved ? Icons.bookmark : Icons.bookmark_border,
                            color: isSaved ? const Color(0xFF1F3C88) : Colors.black54,
                          ),
                          tooltip: isSaved ? 'Remove Save' : 'Save Venue',
                          onPressed: () => _toggleSave(context, isSaved),
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        location,
                        style: const TextStyle(
                          fontSize: 13,
                          color: Colors.grey,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          const Icon(
                            Icons.star,
                            size: 16,
                            color: Colors.amber,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            rating.toString(),
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            price,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
