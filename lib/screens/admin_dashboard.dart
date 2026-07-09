import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class AdminDashboard extends StatelessWidget {
  const AdminDashboard({super.key});

  @override
  Widget build(BuildContext context) {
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
          title: const Text('Admin Dashboard'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance
                .collection('venues')
                .where('status', isEqualTo: 'pending')
                .snapshots(),
            builder: (context, snapshot) {
              // ✅ loading
              if (snapshot.connectionState ==
                  ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator());
              }

              // ✅ error
              if (snapshot.hasError) {
                return const Center(
                  child: Text("Error loading venues"),
                );
              }

              final venues = snapshot.data!.docs;

              if (venues.isEmpty) {
                return const Center(
                  child: Text("No pending venues"),
                );
              }

              return ListView.builder(
                itemCount: venues.length,
                itemBuilder: (context, index) {
                  final venue = venues[index];
                  final data =
                  venue.data() as Map<String, dynamic>;

                  return Card(
                    margin: const EdgeInsets.symmetric(
                        vertical: 10),
                    child: ListTile(
                      leading: const Icon(Icons.location_city),

                      // ✅ اسم القاعة
                      title: Text(data['name'] ?? '-'),

                      // ✅ التفاصيل
                      subtitle: Column(
                        crossAxisAlignment:
                        CrossAxisAlignment.start,
                        children: [
                          Text("Location: ${data['location'] ?? '-'}"),
                          Text("Price: JOD ${data['price'] ?? '-'}"),
                          Text("Capacity: ${data['capacity'] ?? '-'}"),
                          Text("Status: ${data['status'] ?? '-'}"),
                        ],
                      ),

                      // ✅ approve / reject
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          // ✅ approve
                          IconButton(
                            icon: const Icon(Icons.check,
                                color: Colors.green),
                            onPressed: () {
                              FirebaseFirestore.instance
                                  .collection('venues')
                                  .doc(venue.id)
                                  .update({'status': 'approved'});
                            },
                          ),

                          // ❌ reject
                          IconButton(
                            icon: const Icon(Icons.close,
                                color: Colors.red),
                            onPressed: () {
                              FirebaseFirestore.instance
                                  .collection('venues')
                                  .doc(venue.id)
                                  .update({'status': 'rejected'});
                            },
                          ),
                        ],
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }
}