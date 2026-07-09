import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

class ManageVenueCalendarScreen extends StatefulWidget {
  final String venueId;
  final String venueName;

  const ManageVenueCalendarScreen({
    super.key,
    required this.venueId,
    required this.venueName,
  });

  @override
  State<ManageVenueCalendarScreen> createState() =>
      _ManageVenueCalendarScreenState();
}

class _ManageVenueCalendarScreenState extends State<ManageVenueCalendarScreen> {
  DateTime? selectedDate;
  TimeOfDay? selectedStartTime;
  TimeOfDay? selectedEndTime;
  bool isSaving = false;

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
      initialTime: selectedStartTime!,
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

  int _clockStringToMinutes(String value) {
    final parts = value.split(':');
    if (parts.length != 2) return 0;
    return (int.tryParse(parts[0]) ?? 0) * 60 + (int.tryParse(parts[1]) ?? 0);
  }

  String _prettyTime(TimeOfDay? time) {
    if (time == null) return '-';
    return time.format(context);
  }

  Color _statusColor(String status) {
    if (status == 'approved') return Colors.green;
    if (status == 'pending') return Colors.orange;
    if (status == 'blocked') return Colors.red;
    if (status == 'rejected') return Colors.grey;
    return Colors.blueGrey;
  }

  Future<bool> _hasOverlap() async {
    if (selectedDate == null || selectedStartTime == null || selectedEndTime == null) {
      return false;
    }

    final dateKey = _formatDate(selectedDate!);
    final snapshot = await FirebaseFirestore.instance
        .collection('venues')
        .doc(widget.venueId)
        .collection('calendar')
        .where('date', isEqualTo: dateKey)
        .get();

    final newStart = _timeToMinutes(selectedStartTime!);
    final newEnd = _timeToMinutes(selectedEndTime!);

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final status = data['status'] ?? '';
      if (status == 'rejected') continue;

      final existingStart = _clockStringToMinutes(data['startTime'] ?? '');
      final existingEnd = _clockStringToMinutes(data['endTime'] ?? '');

      final overlaps = newStart < existingEnd && newEnd > existingStart;
      if (overlaps) return true;
    }

    return false;
  }

  Future<void> addManualBlock() async {
    if (selectedDate == null || selectedStartTime == null || selectedEndTime == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select date, start time, and end time')),
      );
      return;
    }

    try {
      setState(() => isSaving = true);

      final hasOverlap = await _hasOverlap();
      if (hasOverlap) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('This time overlaps with an existing slot')),
        );
        return;
      }

      final user = FirebaseAuth.instance.currentUser;
      final dateKey = _formatDate(selectedDate!);
      final startText = _formatTime(selectedStartTime!);
      final endText = _formatTime(selectedEndTime!);

      await FirebaseFirestore.instance
          .collection('venues')
          .doc(widget.venueId)
          .collection('calendar')
          .add({
        'date': dateKey,
        'startTime': startText,
        'endTime': endText,
        'status': 'blocked',
        'source': 'manual',
        'venueId': widget.venueId,
        'ownerId': user?.uid ?? '',
        'createdAt': Timestamp.now(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Manual block added successfully ✅')),
      );

      setState(() {
        selectedDate = null;
        selectedStartTime = null;
        selectedEndTime = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to add block: $e')),
      );
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Future<void> removeManualBlock(String docId) async {
    try {
      await FirebaseFirestore.instance
          .collection('venues')
          .doc(widget.venueId)
          .collection('calendar')
          .doc(docId)
          .delete();

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Manual block removed ✅')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to remove block: $e')),
      );
    }
  }

  List<QueryDocumentSnapshot<Map<String, dynamic>>> _sortDocs(
      List<QueryDocumentSnapshot<Map<String, dynamic>>> docs,
      ) {
    docs.sort((a, b) {
      final aData = a.data();
      final bData = b.data();

      final aDate = aData['date'] ?? '';
      final bDate = bData['date'] ?? '';
      final dateCompare = aDate.compareTo(bDate);
      if (dateCompare != 0) return dateCompare;

      final aStart = _clockStringToMinutes(aData['startTime'] ?? '');
      final bStart = _clockStringToMinutes(bData['startTime'] ?? '');
      return aStart.compareTo(bStart);
    });
    return docs;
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
        appBar: AppBar(
          title: Text('${widget.venueName} Calendar'),
        ),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Add Manual Unavailable Time',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: pickDate,
                          child: const Text('Select Date'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        selectedDate == null
                            ? 'Date: -'
                            : 'Date: ${_formatDate(selectedDate!)}',
                      ),
                      const SizedBox(height: 12),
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
                      const SizedBox(height: 10),
                      Text('Start: ${_prettyTime(selectedStartTime)}'),
                      Text('End: ${_prettyTime(selectedEndTime)}'),
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isSaving ? null : addManualBlock,
                          icon: const Icon(Icons.block),
                          label: isSaving
                              ? const Text('Saving...')
                              : const Text('Block This Slot'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Text(
                'Current Calendar Slots',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: FirebaseFirestore.instance
                      .collection('venues')
                      .doc(widget.venueId)
                      .collection('calendar')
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
                        child: Text('No calendar slots yet'),
                      );
                    }

                    final docs = _sortDocs(snapshot.data!.docs.toList());

                    return ListView.builder(
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final data = doc.data();
                        final status = data['status'] ?? '';
                        final source = data['source'] ?? '';

                        return Card(
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          child: ListTile(
                            leading: Icon(
                              source == 'manual' ? Icons.block : Icons.event,
                              color: _statusColor(status),
                            ),
                            title: Text('${data['date'] ?? '-'}'),
                            subtitle: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('${data['startTime'] ?? '-'} → ${data['endTime'] ?? '-'}'),
                                Text('Status: $status'),
                                Text('Source: $source'),
                              ],
                            ),
                            trailing: source == 'manual'
                                ? IconButton(
                              icon: const Icon(Icons.delete, color: Colors.red),
                              onPressed: () => removeManualBlock(doc.id),
                            )
                                : null,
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
