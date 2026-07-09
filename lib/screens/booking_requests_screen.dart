import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class BookingRequestsScreen extends StatelessWidget {
  const BookingRequestsScreen({super.key});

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
    if (status == 'rejected') return false;

    final endDateTime = _combineDateAndTime(
      data['date']?.toString(),
      data['endTime']?.toString(),
    );

    if (endDateTime == null) return true;
    return endDateTime.isAfter(DateTime.now());
  }

  List<QueryDocumentSnapshot> _sortBookings(List<QueryDocumentSnapshot> docs) {
    docs.sort((a, b) {
      final aData = a.data() as Map<String, dynamic>;
      final bData = b.data() as Map<String, dynamic>;

      final aCreated = aData['createdAt'];
      final bCreated = bData['createdAt'];

      final aDate = aCreated is Timestamp
          ? aCreated.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);
      final bDate = bCreated is Timestamp
          ? bCreated.toDate()
          : DateTime.fromMillisecondsSinceEpoch(0);

      return bDate.compareTo(aDate);
    });

    return docs;
  }

  @override
  Widget build(BuildContext context) {
    final uid = FirebaseAuth.instance.currentUser?.uid;

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Booking Requests')),
        body: uid == null
            ? const Center(child: Text('Please sign in first'))
            : Padding(
          padding: const EdgeInsets.all(16),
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
                return const Center(child: Text('No booking requests yet'));
              }

              final allBookings = _sortBookings(snapshot.data!.docs.toList());
              final bookings = allBookings.where((doc) {
                final data = doc.data() as Map<String, dynamic>;
                return _shouldShowBooking(data);
              }).toList();

              if (bookings.isEmpty) {
                return const Center(child: Text('No active booking requests right now'));
              }

              return ListView.builder(
                itemCount: bookings.length,
                itemBuilder: (context, index) {
                  final booking = bookings[index];
                  final data = booking.data() as Map<String, dynamic>;
                  final status = data['status'] ?? '';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.event),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  data['venueName'] ?? '',
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: _statusColor(status).withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  status,
                                  style: TextStyle(
                                    color: _statusColor(status),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Text('Date: ${data['date'] ?? '-'}'),
                          Text('Time: ${data['startTime'] ?? '-'} → ${data['endTime'] ?? '-'}'),
                          Text('Guests: ${data['guests'] ?? '-'}'),
                          Text('Event: ${data['eventType'] ?? '-'}'),
                          Text('Price: JOD ${data['price'] ?? '-'}'),
                          if (status == 'pending') ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: ElevatedButton.icon(
                                    onPressed: () => _approveBooking(context, booking.id, data),
                                    icon: const Icon(Icons.check),
                                    label: const Text('Approve'),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _rejectBooking(context, booking.id, data),
                                    icon: const Icon(Icons.close, color: Colors.red),
                                    label: const Text(
                                      'Reject',
                                      style: TextStyle(color: Colors.red),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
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
