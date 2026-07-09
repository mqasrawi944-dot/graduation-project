import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class MyBookingsScreen extends StatelessWidget {
  const MyBookingsScreen({super.key});

  Color _statusColor(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Colors.green;
      case 'rejected':
        return Colors.red;
      case 'pending':
        return Colors.orange;
      case 'cancelled':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  IconData _statusIcon(String status) {
    switch (status.toLowerCase()) {
      case 'approved':
        return Icons.check_circle;
      case 'rejected':
        return Icons.cancel;
      case 'pending':
        return Icons.hourglass_top;
      case 'cancelled':
        return Icons.remove_circle;
      default:
        return Icons.info;
    }
  }

  DateTime? _combineDateAndTime(String? date, String? time) {
    if (date == null || date.isEmpty || time == null || time.isEmpty) {
      return null;
    }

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

  String _bookingStateLabel(Map<String, dynamic> data) {
    final status = (data['status'] ?? 'unknown').toString().toLowerCase();

    if (status == 'cancelled') return 'Cancelled';

    final bookingEnd = _combineDateAndTime(
      data['date']?.toString(),
      data['endTime']?.toString(),
    );

    if (bookingEnd != null && bookingEnd.isBefore(DateTime.now())) {
      return 'Finished';
    }

    if (status.isEmpty) return 'Unknown';
    return status[0].toUpperCase() + status.substring(1);
  }

  Color _bookingStateColor(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString().toLowerCase();

    if (status == 'cancelled') return Colors.grey;

    final bookingEnd = _combineDateAndTime(
      data['date']?.toString(),
      data['endTime']?.toString(),
    );

    if (bookingEnd != null && bookingEnd.isBefore(DateTime.now())) {
      return Colors.blueGrey;
    }

    return _statusColor(status);
  }

  IconData _bookingStateIcon(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString().toLowerCase();

    if (status == 'cancelled') return Icons.remove_circle;

    final bookingEnd = _combineDateAndTime(
      data['date']?.toString(),
      data['endTime']?.toString(),
    );

    if (bookingEnd != null && bookingEnd.isBefore(DateTime.now())) {
      return Icons.history;
    }

    return _statusIcon(status);
  }

  bool _canCancelBooking(Map<String, dynamic> data) {
    final status = (data['status'] ?? '').toString().toLowerCase();
    if (status != 'pending') return false;

    final bookingEnd = _combineDateAndTime(
      data['date']?.toString(),
      data['endTime']?.toString(),
    );

    if (bookingEnd == null) return true;
    return bookingEnd.isAfter(DateTime.now());
  }

  Future<void> _cancelPendingBooking(
      BuildContext context,
      String bookingId,
      Map<String, dynamic> data,
      ) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Cancel Booking'),
        content: const Text(
          'Are you sure you want to cancel this pending booking?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Yes, Cancel'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      final venueId = data['venueId'];
      if (venueId == null || venueId.toString().isEmpty) {
        throw Exception('Missing venueId');
      }

      final batch = FirebaseFirestore.instance.batch();

      final bookingRef =
      FirebaseFirestore.instance.collection('bookings').doc(bookingId);

      final calendarRef = FirebaseFirestore.instance
          .collection('venues')
          .doc(venueId)
          .collection('calendar')
          .doc(bookingId);

      batch.update(bookingRef, {
        'status': 'cancelled',
        'cancelledAt': Timestamp.now(),
      });

      batch.delete(calendarRef);

      await batch.commit();

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking cancelled successfully ✅')),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to cancel booking: $e')),
        );
      }
    }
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
          title: const Text('My Bookings'),
        ),
        body: user == null
            ? const Center(
          child: Text('Please sign in first'),
        )
            : StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('bookings')
              .where('userId', isEqualTo: user.uid)
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }

            if (snapshot.hasError) {
              return Center(
                child: Text('Error: ${snapshot.error}'),
              );
            }

            if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
              return const Center(
                child: Text('No bookings yet'),
              );
            }

            final bookings = _sortBookings(snapshot.data!.docs.toList());

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: bookings.length,
              itemBuilder: (context, index) {
                final booking = bookings[index];
                final data = booking.data() as Map<String, dynamic>;

                final stateLabel = _bookingStateLabel(data);
                final stateColor = _bookingStateColor(data);
                final stateIcon = _bookingStateIcon(data);
                final canCancel = _canCancelBooking(data);

                return Card(
                  margin: const EdgeInsets.only(bottom: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.location_city,
                              color: Color(0xFF1F3C88),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                data['venueName'] ?? 'Venue',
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
                                color: stateColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    stateIcon,
                                    size: 16,
                                    color: stateColor,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    stateLabel,
                                    style: TextStyle(
                                      color: stateColor,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            const Icon(Icons.calendar_today, size: 18),
                            const SizedBox(width: 8),
                            Text('Date: ${data['date'] ?? '-'}'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.access_time, size: 18),
                            const SizedBox(width: 8),
                            Text(
                              'Time: ${data['startTime'] ?? '-'} → ${data['endTime'] ?? '-'}',
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.groups, size: 18),
                            const SizedBox(width: 8),
                            Text('Guests: ${data['guests'] ?? '-'}'),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(Icons.celebration, size: 18),
                            const SizedBox(width: 8),
                            Text('Event: ${data['eventType'] ?? '-'}'),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Total: JOD ${data['price'] ?? '-'}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: Color(0xFF1F3C88),
                          ),
                        ),
                        if (canCancel) ...[
                          const SizedBox(height: 16),
                          SizedBox(
                            width: double.infinity,
                            child: OutlinedButton.icon(
                              onPressed: () => _cancelPendingBooking(
                                context,
                                booking.id,
                                data,
                              ),
                              icon: const Icon(Icons.close, color: Colors.red),
                              label: const Text(
                                'Cancel Booking',
                                style: TextStyle(color: Colors.red),
                              ),
                            ),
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
    );
  }
}
