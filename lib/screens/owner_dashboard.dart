import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'add_venue_screen.dart';
import 'edit_venue_screen.dart';
import 'manage_venue_calendar_screen.dart';

class OwnerDashboard extends StatelessWidget {
  const OwnerDashboard({super.key});

  Future<void> _deleteVenue(BuildContext context, String venueId) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete Venue'),
        content: const Text('Are you sure you want to delete this venue?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      await FirebaseFirestore.instance.collection('venues').doc(venueId).delete();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venue deleted successfully')),
        );
      }
    }
  }

  Future<void> _approveBooking(
      BuildContext context,
      String bookingId,
      Map<String, dynamic> data,
      ) async {
    try {
      final venueId = data['venueId'];
      if (venueId == null || venueId.toString().isEmpty) {
        throw Exception('Missing venueId in booking');
      }

      final batch = FirebaseFirestore.instance.batch();

      final bookingRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
      final calendarRef = FirebaseFirestore.instance
          .collection('venues')
          .doc(venueId)
          .collection('calendar')
          .doc(bookingId);

      batch.update(bookingRef, {
        'status': 'approved',
      });

      batch.set(
        calendarRef,
        {
          'date': data['date'] ?? '',
          'startTime': data['startTime'] ?? '',
          'endTime': data['endTime'] ?? '',
          'status': 'approved',
          'source': 'app',
          'bookingId': bookingId,
          'venueId': venueId,
          'ownerId': data['ownerId'] ?? '',
          'userId': data['userId'] ?? '',
          'createdAt': data['createdAt'] ?? Timestamp.now(),
        },
        SetOptions(merge: true),
      );

      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking approved and calendar updated ✅')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to approve booking: $e')),
        );
      }
    }
  }

  Future<void> _rejectBooking(
      BuildContext context,
      String bookingId,
      Map<String, dynamic> data,
      ) async {
    try {
      final venueId = data['venueId'];
      if (venueId == null || venueId.toString().isEmpty) {
        throw Exception('Missing venueId in booking');
      }

      final batch = FirebaseFirestore.instance.batch();

      final bookingRef = FirebaseFirestore.instance.collection('bookings').doc(bookingId);
      final calendarRef = FirebaseFirestore.instance
          .collection('venues')
          .doc(venueId)
          .collection('calendar')
          .doc(bookingId);

      batch.update(bookingRef, {
        'status': 'rejected',
      });

      // نحرر الفترة من التقويم لأن الحجز انرفض
      batch.delete(calendarRef);

      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking rejected and slot released ✅')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to reject booking: $e')),
        );
      }
    }
  }

  Color _statusColor(String status) {
    if (status == 'approved') return Colors.green;
    if (status == 'rejected') return Colors.red;
    if (status == 'pending') return Colors.orange;
    if (status == 'blocked') return Colors.deepOrange;
    return Colors.grey;
  }

  DateTime? _combineDateAndTime(String? date, String? time) {
    if (date == null || date.isEmpty || time == null || time.isEmpty) return null;

    try {
      final dateParts = date.split('-');
      final timeParts = time.split(':');

      if (dateParts.length != 3 || timeParts.length != 2) return null;

      return DateTime(
        int.parse(dateParts[0]),
        int.parse(dateParts[1]),
        int.parse(dateParts[2]),
        int.parse(timeParts[0]),
        int.parse(timeParts[1]),
      );
    } catch (_) {
      return null;
    }
  }

  bool _shouldShowBooking(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString();

    // المرفوض ما نعرضه مباشرة
    if (status == 'rejected') return false;

    final endDateTime = _combineDateAndTime(
      data['date']?.toString(),
      data['endTime']?.toString(),
    );

    // إذا ما قدرنا نبني الوقت، نخليه يبين احتياط
    if (endDateTime == null) return true;

    // إذا انتهى وقته، يختفي من الواجهة تلقائيا
    return endDateTime.isAfter(DateTime.now());
  }

  List<QueryDocumentSnapshot> _sortBookings(List<QueryDocumentSnapshot> docs) {
    docs.sort((a, b) {
      final aData = a.data() as Map<String, dynamic>;
      final bData = b.data() as Map<String, dynamic>;

      final aCreated = aData['createdAt'];
      final bCreated = bData['createdAt'];

      final aDate = aCreated is Timestamp ? aCreated.toDate() : DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = bCreated is Timestamp ? bCreated.toDate() : DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return docs;
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Owner Dashboard')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => const AddVenueScreen(),
                      ),
                    );
                  },
                  child: const Text('Add New Venue'),
                ),
              ),
              const SizedBox(height: 20),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'My Venues',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                height: 250,
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('venues')
                      .where('ownerId', isEqualTo: uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(child: Text('No venues yet'));
                    }

                    final venues = snapshot.data!.docs;

                    return ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: venues.length,
                      itemBuilder: (context, index) {
                        final venue = venues[index];
                        final data = venue.data() as Map<String, dynamic>;

                        return SizedBox(
                          width: 280,
                          child: Card(
                            margin: const EdgeInsets.only(right: 12),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(Icons.location_city),
                                      const Spacer(),
                                      IconButton(
                                        tooltip: 'Manage Calendar',
                                        icon: const Icon(
                                          Icons.calendar_month,
                                          color: Colors.deepPurple,
                                        ),
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => ManageVenueCalendarScreen(
                                                venueId: venue.id,
                                                venueName: data['name'] ?? 'Venue',
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        tooltip: 'Edit Venue',
                                        icon: const Icon(
                                          Icons.edit,
                                          color: Colors.blue,
                                        ),
                                        onPressed: () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) => EditVenueScreen(
                                                venueId: venue.id,
                                                name: data['name'] ?? '',
                                                price: (data['price'] ?? '').toString(),
                                                location: data['location'] ?? '',
                                                capacity: (data['capacity'] ?? '').toString(),
                                                description: data['description'] ?? '',
                                                images: List<String>.from(data['images'] ?? []),
                                                video: data['video'] ?? '',
                                                mediaMode: data['mediaMode'] ?? 'local',
                                              ),
                                            ),
                                          );
                                        },
                                      ),
                                      IconButton(
                                        tooltip: 'Delete Venue',
                                        icon: const Icon(
                                          Icons.delete,
                                          color: Colors.red,
                                        ),
                                        onPressed: () => _deleteVenue(context, venue.id),
                                      ),
                                    ],
                                  ),
                                  Text(
                                    data['name'] ?? '',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text('JOD ${data['price'] ?? ''}'),
                                  Text('Location: ${data['location'] ?? ''}'),
                                  Text('Capacity: ${data['capacity'] ?? ''}'),
                                  const SizedBox(height: 6),
                                  Text(
                                    'Status: ${data['status'] ?? ''}',
                                    style: TextStyle(
                                      color: _statusColor(data['status'] ?? ''),
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              const SizedBox(height: 20),
              const Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Bookings',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('bookings')
                      .where('ownerId', isEqualTo: uid)
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(child: Text('No bookings yet'));
                    }

                    final allBookings = _sortBookings(snapshot.data!.docs.toList());

                    final bookings = allBookings.where((doc) {
                      final data = doc.data() as Map<String, dynamic>;
                      return _shouldShowBooking(data);
                    }).toList();

                    if (bookings.isEmpty) {
                      return const Center(child: Text('No active bookings right now'));
                    }

                    return ListView.builder(
                      itemCount: bookings.length,
                      itemBuilder: (context, index) {
                        final booking = bookings[index];
                        final data = booking.data() as Map<String, dynamic>;
                        final status = data['status'] ?? '';

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          child: ListTile(
                            leading: const Icon(Icons.event),
                            title: Text(data['venueName'] ?? ''),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Date: ${data['date'] ?? '-'}'),
                                Text('Time: ${data['startTime'] ?? '-'} → ${data['endTime'] ?? '-'}'),
                                Text('Guests: ${data['guests'] ?? '-'}'),
                                Text('Event: ${data['eventType'] ?? '-'}'),
                                Text(
                                  'Status: $status',
                                  style: TextStyle(
                                    color: _statusColor(status),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            trailing: status == 'pending'
                                ? Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.check, color: Colors.green),
                                  onPressed: () => _approveBooking(context, booking.id, data),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.close, color: Colors.red),
                                  onPressed: () => _rejectBooking(context, booking.id, data),
                                ),
                              ],
                            )
                                : const SizedBox.shrink(),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
