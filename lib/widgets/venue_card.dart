import 'package:flutter/material.dart';

class VenueCard extends StatelessWidget {
  final String name;
  final String city;
  final int price;

  const VenueCard({
    super.key,
    required this.name,
    required this.city,
    required this.price,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      child: ListTile(
        leading: const Icon(Icons.location_city),
        title: Text(name,
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(city),
        trailing: Text('JOD $price',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
    );
  }
}