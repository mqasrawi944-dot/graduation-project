import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'venue_details_screen.dart';

class HallsScreen extends StatefulWidget {
  const HallsScreen({super.key});

  @override
  State<HallsScreen> createState() => _HallsScreenState();
}

class _HallsScreenState extends State<HallsScreen> {
  final TextEditingController searchController = TextEditingController();

  String query = '';
  String selectedSort = 'Newest';
  String selectedLocation = 'All';
  String selectedPriceFilter = 'Any';
  String selectedCapacityFilter = 'Any';

  final List<String> sortOptions = const [
    'Newest',
    'Lowest Price',
    'Highest Price',
    'Highest Capacity',
  ];

  final List<String> priceOptions = const [
    'Any',
    'Under 100',
    '100 - 300',
    'Above 300',
  ];

  final List<String> capacityOptions = const [
    'Any',
    'Under 100',
    '100 - 300',
    'Above 300',
  ];

  @override
  void dispose() {
    searchController.dispose();
    super.dispose();
  }

  bool _matchesPriceFilter(double price) {
    switch (selectedPriceFilter) {
      case 'Under 100':
        return price < 100;
      case '100 - 300':
        return price >= 100 && price <= 300;
      case 'Above 300':
        return price > 300;
      case 'Any':
      default:
        return true;
    }
  }

  bool _matchesCapacityFilter(int capacity) {
    switch (selectedCapacityFilter) {
      case 'Under 100':
        return capacity < 100;
      case '100 - 300':
        return capacity >= 100 && capacity <= 300;
      case 'Above 300':
        return capacity > 300;
      case 'Any':
      default:
        return true;
    }
  }

  List<String> _extractLocations(List<QueryDocumentSnapshot> docs) {
    final set = <String>{'All'};
    for (final doc in docs) {
      final data = doc.data() as Map<String, dynamic>;
      final location = (data['location'] ?? '').toString().trim();
      if (location.isNotEmpty) {
        set.add(location);
      }
    }
    final list = set.toList();
    list.sort((a, b) {
      if (a == 'All') return -1;
      if (b == 'All') return 1;
      return a.toLowerCase().compareTo(b.toLowerCase());
    });
    return list;
  }

  List<QueryDocumentSnapshot> _filterAndSort(List<QueryDocumentSnapshot> docs) {
    var filtered = docs.where((doc) {
      final data = doc.data() as Map<String, dynamic>;
      final name = (data['name'] ?? '').toString().toLowerCase();
      final location = (data['location'] ?? '').toString();
      final locationNormalized = location.toLowerCase();
      final description = (data['description'] ?? '').toString().toLowerCase();
      final q = query.trim().toLowerCase();
      final price = (data['price'] as num?)?.toDouble() ?? 0;
      final capacity = (data['capacity'] as num?)?.toInt() ?? 0;

      final searchMatches = q.isEmpty ||
          name.contains(q) ||
          locationNormalized.contains(q) ||
          description.contains(q);

      final locationMatches =
          selectedLocation == 'All' || location == selectedLocation;

      final priceMatches = _matchesPriceFilter(price);
      final capacityMatches = _matchesCapacityFilter(capacity);

      return searchMatches && locationMatches && priceMatches && capacityMatches;
    }).toList();

    filtered.sort((a, b) {
      final aData = a.data() as Map<String, dynamic>;
      final bData = b.data() as Map<String, dynamic>;

      switch (selectedSort) {
        case 'Lowest Price':
          final aPrice = (aData['price'] as num?)?.toDouble() ?? 0;
          final bPrice = (bData['price'] as num?)?.toDouble() ?? 0;
          return aPrice.compareTo(bPrice);
        case 'Highest Price':
          final aPrice = (aData['price'] as num?)?.toDouble() ?? 0;
          final bPrice = (bData['price'] as num?)?.toDouble() ?? 0;
          return bPrice.compareTo(aPrice);
        case 'Highest Capacity':
          final aCap = (aData['capacity'] as num?)?.toInt() ?? 0;
          final bCap = (bData['capacity'] as num?)?.toInt() ?? 0;
          return bCap.compareTo(aCap);
        case 'Newest':
        default:
          final aCreated = aData['createdAt'];
          final bCreated = bData['createdAt'];
          final aDate = aCreated is Timestamp
              ? aCreated.toDate()
              : DateTime.fromMillisecondsSinceEpoch(0);
          final bDate = bCreated is Timestamp
              ? bCreated.toDate()
              : DateTime.fromMillisecondsSinceEpoch(0);
          return bDate.compareTo(aDate);
      }
    });

    return filtered;
  }

  void _openFilterSheet(List<String> locationOptions) {
    String tempLocation = selectedLocation;
    String tempPrice = selectedPriceFilter;
    String tempCapacity = selectedCapacityFilter;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(context).viewInsets.bottom + 20,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Filter Halls',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text('Location', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: tempLocation,
                    items: locationOptions
                        .map((location) => DropdownMenuItem(
                      value: location,
                      child: Text(location),
                    ))
                        .toList(),
                    onChanged: (value) {
                      setModalState(() {
                        tempLocation = value ?? 'All';
                      });
                    },
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('Price', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: priceOptions.map((option) {
                      return ChoiceChip(
                        label: Text(option),
                        selected: tempPrice == option,
                        onSelected: (_) {
                          setModalState(() {
                            tempPrice = option;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 16),
                  const Text('Capacity', style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: capacityOptions.map((option) {
                      return ChoiceChip(
                        label: Text(option),
                        selected: tempCapacity == option,
                        onSelected: (_) {
                          setModalState(() {
                            tempCapacity = option;
                          });
                        },
                      );
                    }).toList(),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            setState(() {
                              selectedLocation = 'All';
                              selectedPriceFilter = 'Any';
                              selectedCapacityFilter = 'Any';
                            });
                            Navigator.pop(context);
                          },
                          child: const Text('Reset'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            setState(() {
                              selectedLocation = tempLocation;
                              selectedPriceFilter = tempPrice;
                              selectedCapacityFilter = tempCapacity;
                            });
                            Navigator.pop(context);
                          },
                          child: const Text('Apply'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          },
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
        appBar: AppBar(title: const Text('Halls')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              TextField(
                controller: searchController,
                onChanged: (value) {
                  setState(() {
                    query = value;
                  });
                },
                decoration: InputDecoration(
                  hintText: 'Search halls by name, location, or description',
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: query.isEmpty
                      ? null
                      : IconButton(
                    onPressed: () {
                      searchController.clear();
                      setState(() {
                        query = '';
                      });
                    },
                    icon: const Icon(Icons.close),
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 40,
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        itemCount: sortOptions.length,
                        itemBuilder: (context, index) {
                          final option = sortOptions[index];
                          final isSelected = selectedSort == option;

                          return Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(option),
                              selected: isSelected,
                              onSelected: (_) {
                                setState(() {
                                  selectedSort = option;
                                });
                              },
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              StreamBuilder<QuerySnapshot>(
                stream: FirebaseFirestore.instance
                    .collection('venues')
                    .where('status', isEqualTo: 'approved')
                    .snapshots(),
                builder: (context, snapshot) {
                  final docs = snapshot.data?.docs ?? [];
                  final locationOptions = _extractLocations(docs);

                  return Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: [
                                if (selectedLocation != 'All')
                                  Chip(label: Text('Location: $selectedLocation')),
                                if (selectedPriceFilter != 'Any')
                                  Chip(label: Text('Price: $selectedPriceFilter')),
                                if (selectedCapacityFilter != 'Any')
                                  Chip(label: Text('Capacity: $selectedCapacityFilter')),
                                if (selectedLocation == 'All' &&
                                    selectedPriceFilter == 'Any' &&
                                    selectedCapacityFilter == 'Any')
                                  const Chip(label: Text('No filters applied')),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          OutlinedButton.icon(
                            onPressed: () => _openFilterSheet(locationOptions),
                            icon: const Icon(Icons.tune),
                            label: const Text('Filters'),
                          ),
                        ],
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: FirebaseFirestore.instance
                      .collection('venues')
                      .where('status', isEqualTo: 'approved')
                      .snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (snapshot.hasError) {
                      return Center(child: Text('Error: ${snapshot.error}'));
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(child: Text('No halls available'));
                    }

                    final halls = _filterAndSort(snapshot.data!.docs);

                    if (halls.isEmpty) {
                      return const Center(
                        child: Text('No halls match your filters'),
                      );
                    }

                    return ListView.builder(
                      itemCount: halls.length,
                      itemBuilder: (context, index) {
                        final hall = halls[index];
                        final data = hall.data() as Map<String, dynamic>;

                        return _HallListCard(
                          venueId: hall.id,
                          imageUrl: data['image'] ?? '',
                          title: data['name'] ?? '',
                          location: data['location'] ?? '',
                          description: data['description'] ?? '',
                          price: 'JOD ${data['price'] ?? ''}',
                          rating: 4.5,
                          capacity: (data['capacity'] ?? '').toString(),
                          latitude: (data['latitude'] as num?)?.toDouble() ?? 31.95,
                          longitude: (data['longitude'] as num?)?.toDouble() ?? 35.91,
                          ownerId: data['ownerId'] ?? '',
                          images: List<String>.from(data['images'] ?? []),
                          video: data['video'] ?? '',
                          mediaMode: data['mediaMode'] ?? 'local',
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

class _HallListCard extends StatelessWidget {
  final String venueId;
  final String imageUrl;
  final String title;
  final String location;
  final String description;
  final String price;
  final double rating;
  final String capacity;
  final double latitude;
  final double longitude;
  final String ownerId;
  final List<String> images;
  final String video;
  final String mediaMode;

  const _HallListCard({
    required this.venueId,
    required this.imageUrl,
    required this.title,
    required this.location,
    required this.description,
    required this.price,
    required this.rating,
    required this.capacity,
    required this.latitude,
    required this.longitude,
    required this.ownerId,
    required this.images,
    required this.video,
    required this.mediaMode,
  });

  bool _isNetworkPath(String path) {
    return path.startsWith('http://') || path.startsWith('https://');
  }

  Widget _buildImage() {
    if (imageUrl.isEmpty) {
      return Container(
        color: Colors.grey.shade300,
        child: const Center(
          child: Icon(Icons.image_not_supported, size: 36),
        ),
      );
    }

    if (_isNetworkPath(imageUrl)) {
      return Image.network(
        imageUrl,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade300,
            child: const Center(
              child: Icon(Icons.broken_image, size: 36),
            ),
          );
        },
      );
    }

    return Image.file(
      File(imageUrl),
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          color: Colors.grey.shade300,
          child: const Center(
            child: Icon(Icons.broken_image, size: 36),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => VenueDetailsScreen(
                imageUrl: imageUrl,
                title: title,
                location: location,
                price: price,
                rating: rating,
                latitude: latitude,
                longitude: longitude,
                venueId: venueId,
                ownerId: ownerId,
                images: images,
                video: video,
                mediaMode: mediaMode,
                description: description,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(14),
                child: SizedBox(
                  width: 110,
                  height: 110,
                  child: _buildImage(),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      location,
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      description.trim().isEmpty
                          ? 'No description available'
                          : description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 13),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.groups, size: 16, color: Colors.grey),
                        const SizedBox(width: 4),
                        Text('Capacity: $capacity'),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        const Icon(Icons.star, size: 16, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(rating.toString()),
                        const Spacer(),
                        Text(
                          price,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1F3C88),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
