import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import '../widgets/venue_card_horizontal.dart';

class SavedVenuesScreen extends StatelessWidget {
  const SavedVenuesScreen({super.key});

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _sortSaved(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) {
    docs.sort((a, b) {
      final aData = a.data();
      final bData = b.data();

      final aSaved = aData['savedAt'];
      final bSaved = bData['savedAt'];

      final aDate = aSaved is Timestamp
          ? aSaved.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = bSaved is Timestamp
          ? bSaved.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });
    return docs;
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Saved Venues'),
        ),
        body: user == null
            ? const Center(
          child: Text('Please sign in first'),
        )
            : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .collection('saved_venues')
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(child: Text('Error: ${snapshot.error}'));
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Center(
                child: Text('No saved venues yet'),
              );
            }

            final savedDocs = _sortSaved(snapshot.data!.docs.toList());

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: savedDocs.length,
              itemBuilder: (context, index) {
                final data = savedDocs[index].data();

                return VenueCardHorizontal(
                  imageUrl: data['imageUrl'] ?? '',
                  title: data['title'] ?? '',
                  location: data['location'] ?? '',
                  price: data['price'] ?? '',
                  rating: (data['rating'] as num?)?.toDouble() ?? 4.5,
                  latitude: (data['latitude'] as num?)?.toDouble() ?? 31.95,
                  longitude: (data['longitude'] as num?)?.toDouble() ?? 35.91,
                  venueId: data['venueId'] ?? '',
                  ownerId: data['ownerId'] ?? '',
                  images: List<String>.from(data['images'] ?? []),
                  video: data['video'] ?? '',
                  mediaMode: data['mediaMode'] ?? 'local',
                  description: data['description'] ?? '',
                );
              },
            );
          },
        ),
      ),
    );
  }
}
