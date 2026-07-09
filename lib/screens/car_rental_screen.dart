import 'package:flutter/material.dart';
import 'base_screen.dart';

class CarRentalScreen extends StatelessWidget {
  const CarRentalScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const BaseScreen(
      title: 'Wedding Car Rental',
      filters: ['Price', 'Location'],
    );
  }
}