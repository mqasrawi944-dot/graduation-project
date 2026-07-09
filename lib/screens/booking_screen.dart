import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class BookingScreen extends StatefulWidget {
  final String venueName;
  final String venueId;
  final String ownerId;
  final double price;

  const BookingScreen({
    super.key,
    required this.venueName,
    required this.venueId,
    required this.ownerId,
    required this.price,
  });

  @override
  State<BookingScreen> createState() => _BookingScreenState();
}

class _BookingScreenState extends State<BookingScreen> {
  int currentStep = 0;
  DateTime? selectedDate;
  TimeOfDay? selectedStartTime;
  TimeOfDay? selectedEndTime;
  int guests = 100;
  String eventType = 'Wedding';

  Future<void> pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime(2030),
    );

    if (picked != null) {
      setState(() {
        selectedDate = picked;
        selectedStartTime = null;
        selectedEndTime = null;
      });
    }
  }

  Future<void> pickStartTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 15, minute: 0),
    );

    if (picked != null) {
      setState(() {
        selectedStartTime = picked;
        if (selectedEndTime != null &&
            _timeToMinutes(selectedEndTime!) <= _timeToMinutes(selectedStartTime!)) {
          selectedEndTime = null;
        }
      });
    }
  }

  Future<void> pickEndTime() async {
    if (selectedStartTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select the start time first')),
      );
      return;
    }

    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: selectedStartTime!.hour,
        minute: selectedStartTime!.minute,
      ),
    );

    if (picked != null) {
      if (_timeToMinutes(picked) <= _timeToMinutes(selectedStartTime!)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('End time must be after start time')),
        );
        return;
      }

      setState(() {
        selectedEndTime = picked;
      });
    }
  }

  String _formatDate(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  String _formatTime(TimeOfDay time) {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }

  int _timeToMinutes(TimeOfDay time) {
    return time.hour * 60 + time.minute;
  }

  String _prettyTime(TimeOfDay? time) {
    if (time == null) return '-';
    return time.format(context);
  }

  Future<List<Map<String, dynamic>>> _fetchBlockedSlotsForSelectedDate() async {
    if (selectedDate == null) return [];

    final dateKey = _formatDate(selectedDate!);

    final snapshot = await FirebaseFirestore.instance
        .collection('venues')
        .doc(widget.venueId)
        .collection('calendar')
        .where('date', isEqualTo: dateKey)
        .get();

    return snapshot.docs.map((doc) {
      final data = doc.data();
      data['docId'] = doc.id;
      return data;
    }).toList();
  }

  bool _hasOverlapWithExistingSlots(List<Map<String, dynamic>> slots) {
    if (selectedStartTime == null || selectedEndTime == null) return false;

    final newStart = _timeToMinutes(selectedStartTime!);
    final newEnd = _timeToMinutes(selectedEndTime!);

    for (final slot in slots) {
      final status = slot['status'] ?? '';
      if (status == 'rejected') continue;

      final startText = slot['startTime'] ?? '';
      final endText = slot['endTime'] ?? '';

      if (startText.isEmpty || endText.isEmpty) continue;

      final existingStart = _clockStringToMinutes(startText);
      final existingEnd = _clockStringToMinutes(endText);

      final overlaps = newStart < existingEnd && newEnd > existingStart;
      if (overlaps) return true;
    }

    return false;
  }

  int _clockStringToMinutes(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  Future<void> saveBooking() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || selectedDate == null || selectedStartTime == null || selectedEndTime == null) {
      return;
    }

    final dateKey = _formatDate(selectedDate!);
    final startText = _formatTime(selectedStartTime!);
    final endText = _formatTime(selectedEndTime!);

    final existingSlots = await _fetchBlockedSlotsForSelectedDate();

    if (_hasOverlapWithExistingSlots(existingSlots)) {
      throw Exception('This time slot is not available');
    }

    final bookingRef = FirebaseFirestore.instance.collection('bookings').doc();
    final calendarRef = FirebaseFirestore.instance
        .collection('venues')
        .doc(widget.venueId)
        .collection('calendar')
        .doc(bookingRef.id);

    final batch = FirebaseFirestore.instance.batch();

    batch.set(bookingRef, {
      'bookingId': bookingRef.id,
      'userId': user.uid,
      'venueId': widget.venueId,
      'venueName': widget.venueName,
      'ownerId': widget.ownerId,
      'price': widget.price,
      'date': dateKey,
      'startTime': startText,
      'endTime': endText,
      'guests': guests,
      'eventType': eventType,
      'status': 'pending',
      'createdAt': Timestamp.now(),
    });

    batch.set(calendarRef, {
      'date': dateKey,
      'startTime': startText,
      'endTime': endText,
      'status': 'pending',
      'source': 'app',
      'bookingId': bookingRef.id,
      'venueId': widget.venueId,
      'ownerId': widget.ownerId,
      'userId': user.uid,
      'createdAt': Timestamp.now(),
    });

    await batch.commit();
  }

  Future<void> confirmBooking() async {
    if (selectedDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a date first')),
      );
      return;
    }

    if (selectedStartTime == null || selectedEndTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select start time and end time')),
      );
      return;
    }

    try {
      await saveBooking();

      if (!mounted) return;
      showDialog(
        context: context,
        builder: (_) => AlertDialog(
          title: const Text('Booking Sent ✅'),
          content: const Text('Waiting for approval'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
              },
              child: const Text('OK'),
            )
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Booking failed: $e')),
      );
    }
  }

  Widget _buildUnavailableSlotsPreview() {
    if (selectedDate == null) {
      return const SizedBox.shrink();
    }

    return FutureBuilder<List<Map<String, dynamic>>>(
      future: _fetchBlockedSlotsForSelectedDate(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('Failed to load booked slots'),
          );
        }

        final slots = snapshot.data ?? [];

        if (slots.isEmpty) {
          return const Padding(
            padding: EdgeInsets.only(top: 12),
            child: Text('No booked time slots for this date'),
          );
        }

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Unavailable time slots:',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              ...slots.map((slot) {
                return Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: Text(
                    '${slot['startTime']} - ${slot['endTime']} (${slot['status']})',
                  ),
                );
              }),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Book Venue')),
        body: Stepper(
          currentStep: currentStep,
          onStepContinue: () {
            if (currentStep < 4) {
              setState(() => currentStep++);
            }
          },
          onStepCancel: () {
            if (currentStep > 0) {
              setState(() => currentStep--);
            }
          },
          controlsBuilder: (context, details) {
            return Row(
              children: [
                if (currentStep < 4)
                  ElevatedButton(
                    onPressed: details.onStepContinue,
                    child: const Text('Continue'),
                  ),
                const SizedBox(width: 12),
                if (currentStep > 0)
                  TextButton(
                    onPressed: details.onStepCancel,
                    child: const Text('Back'),
                  ),
              ],
            );
          },
          steps: [
            Step(
              title: const Text('Date'),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  ElevatedButton(
                    onPressed: pickDate,
                    child: const Text('Select Date'),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    selectedDate == null
                        ? 'No date selected'
                        : _formatDate(selectedDate!),
                  ),
                  _buildUnavailableSlotsPreview(),
                ],
              ),
            ),
            Step(
              title: const Text('Time'),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          onPressed: pickStartTime,
                          child: const Text('Start Time'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: pickEndTime,
                          child: const Text('End Time'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text('Start: ${_prettyTime(selectedStartTime)}'),
                  Text('End: ${_prettyTime(selectedEndTime)}'),
                  _buildUnavailableSlotsPreview(),
                ],
              ),
            ),
            Step(
              title: const Text('Guests'),
              content: Column(
                children: [
                  Slider(
                    value: guests.toDouble(),
                    min: 50,
                    max: 500,
                    divisions: 9,
                    label: '$guests guests',
                    onChanged: (val) => setState(() => guests = val.toInt()),
                  ),
                  Text('$guests guests'),
                ],
              ),
            ),
            Step(
              title: const Text('Event'),
              content: DropdownButton<String>(
                value: eventType,
                items: const [
                  DropdownMenuItem(value: 'Wedding', child: Text('Wedding')),
                  DropdownMenuItem(value: 'Engagement', child: Text('Engagement')),
                  DropdownMenuItem(value: 'Party', child: Text('Party')),
                ],
                onChanged: (val) {
                  setState(() => eventType = val!);
                },
              ),
            ),
            Step(
              title: const Text('Confirm'),
              content: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Venue: ${widget.venueName}'),
                  Text('Date: ${selectedDate == null ? '-' : _formatDate(selectedDate!)}'),
                  Text('Start Time: ${_prettyTime(selectedStartTime)}'),
                  Text('End Time: ${_prettyTime(selectedEndTime)}'),
                  Text('Guests: $guests'),
                  Text('Event: $eventType'),
                  const SizedBox(height: 10),
                  Text(
                    'Total: JOD ${widget.price}',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: confirmBooking,
                    child: const Text('Confirm Booking'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
