import 'package:flutter/material.dart';

class BaseScreen extends StatelessWidget {
  final String title;
  final List<String> filters;

  const BaseScreen({
    super.key,
    required this.title,
    required this.filters,
  });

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
        appBar: AppBar(title: Text(title)),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              if (filters.isNotEmpty)
                SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: filters
                        .map(
                          (f) => Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Chip(label: Text(f)),
                      ),
                    )
                        .toList(),
                  ),
                ),
              const SizedBox(height: 16),
              const Expanded(
                child: Center(child: Text('Content here')),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
