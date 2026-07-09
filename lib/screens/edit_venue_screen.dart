import 'dart:io';

import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class EditVenueScreen extends StatefulWidget {
  final String venueId;
  final String name;
  final String price;
  final String location;
  final String capacity;
  final String description;

  // ✅ الوسائط الحالية
  final List<String> images;
  final String video;
  final String mediaMode;

  const EditVenueScreen({
    super.key,
    required this.venueId,
    required this.name,
    required this.price,
    required this.location,
    required this.capacity,
    required this.description,
    required this.images,
    required this.video,
    required this.mediaMode,
  });

  @override
  State<EditVenueScreen> createState() => _EditVenueScreenState();
}

class _EditVenueScreenState extends State<EditVenueScreen> {
  late final TextEditingController nameController;
  late final TextEditingController priceController;
  late final TextEditingController locationController;
  late final TextEditingController capacityController;
  late final TextEditingController descriptionController;

  final ImagePicker _picker = ImagePicker();

  List<String> imagePaths = [];
  String videoPath = '';
  String mediaMode = 'local';

  // ✅ الموقع الحقيقي
  LatLng? selectedLatLng;

  bool isLoading = true;
  bool isSaving = false;

  @override
  void initState() {
    super.initState();
    nameController = TextEditingController(text: widget.name);
    priceController = TextEditingController(text: widget.price);
    locationController = TextEditingController(text: widget.location);
    capacityController = TextEditingController(text: widget.capacity);
    descriptionController = TextEditingController(text: widget.description);

    imagePaths = List<String>.from(widget.images);
    videoPath = widget.video;
    mediaMode = widget.mediaMode;

    loadExistingVenueData();
  }

  Future<void> loadExistingVenueData() async {
    try {
      final doc = await FirebaseFirestore.instance
          .collection('venues')
          .doc(widget.venueId)
          .get();

      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>;
        final latitude = (data['latitude'] as num?)?.toDouble();
        final longitude = (data['longitude'] as num?)?.toDouble();

        if (latitude != null && longitude != null) {
          selectedLatLng = LatLng(latitude, longitude);
        }
      }
    } catch (_) {
      // تجاهل الخطأ هنا حتى لا نوقف الشاشة بالكامل
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
      }
    }
  }

  bool isNetworkPath(String path) {
    return path.startsWith('http://') || path.startsWith('https://');
  }

  Future<String> copyFileToLocalFolder({
    required File sourceFile,
    required String folderName,
  }) async {
    final directory = await getApplicationDocumentsDirectory();
    final folder = Directory('${directory.path}/$folderName');

    if (!await folder.exists()) {
      await folder.create(recursive: true);
    }

    final fileName =
        '${DateTime.now().millisecondsSinceEpoch}_${p.basename(sourceFile.path)}';
    final savedFile = await sourceFile.copy('${folder.path}/$fileName');

    return savedFile.path;
  }

  Future<void> pickMoreImages() async {
    final remainingSlots = 12 - imagePaths.length;

    if (remainingSlots <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Maximum 12 images allowed')),
      );
      return;
    }

    final List<XFile> pickedFiles = await _picker.pickMultiImage(
      imageQuality: 80,
    );

    if (pickedFiles.isEmpty) return;

    final filesToUse = pickedFiles.take(remainingSlots).toList();
    final List<String> newPaths = [];

    for (final file in filesToUse) {
      final path = await copyFileToLocalFolder(
        sourceFile: File(file.path),
        folderName: 'venue_images',
      );
      newPaths.add(path);
    }

    setState(() {
      imagePaths.addAll(newPaths);
      mediaMode = 'local';
    });

    if (pickedFiles.length > remainingSlots && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only first 12 images were kept')),
      );
    }
  }

  Future<void> pickVideo() async {
    final XFile? pickedFile = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 2),
    );

    if (pickedFile == null) return;

    final localPath = await copyFileToLocalFolder(
      sourceFile: File(pickedFile.path),
      folderName: 'venue_videos',
    );

    setState(() {
      videoPath = localPath;
      mediaMode = 'local';
    });
  }

  Future<void> pickLocationOnMap() async {
    final LatLng? pickedLocation = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => LocationPickerScreen(
          initialLocation: selectedLatLng,
        ),
      ),
    );

    if (pickedLocation != null) {
      setState(() {
        selectedLatLng = pickedLocation;
      });
    }
  }

  Future<void> updateVenue() async {
    if (selectedLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick the venue location on the map')),
      );
      return;
    }

    try {
      setState(() => isSaving = true);

      await FirebaseFirestore.instance
          .collection('venues')
          .doc(widget.venueId)
          .update({
        'name': nameController.text.trim(),
        'price': double.tryParse(priceController.text.trim()) ?? 0,
        'location': locationController.text.trim(),
        'capacity': int.tryParse(capacityController.text.trim()) ?? 0,
        'description': descriptionController.text.trim(),
        'images': imagePaths,
        'image': imagePaths.isNotEmpty ? imagePaths.first : '',
        'video': videoPath,
        'mediaMode': mediaMode,
        'latitude': selectedLatLng!.latitude,
        'longitude': selectedLatLng!.longitude,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venue updated successfully')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Update failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isSaving = false);
      }
    }
  }

  Widget buildField(
      String hint,
      TextEditingController controller, {
        TextInputType type = TextInputType.text,
        int maxLines = 1,
      }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        keyboardType: type,
        maxLines: maxLines,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
          ),
        ),
      ),
    );
  }

  Widget buildImagesPreview() {
    if (imagePaths.isEmpty) {
      return GestureDetector(
        onTap: pickMoreImages,
        child: Container(
          height: 160,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.add_photo_alternate_outlined, size: 40),
              SizedBox(height: 8),
              Text('Tap to add venue images'),
            ],
          ),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 110,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: imagePaths.length,
            itemBuilder: (context, index) {
              final path = imagePaths[index];

              return Stack(
                children: [
                  Container(
                    width: 110,
                    margin: const EdgeInsets.only(right: 12),
                    clipBehavior: Clip.antiAlias,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      color: Colors.grey.shade200,
                    ),
                    child: isNetworkPath(path)
                        ? Image.network(
                      path,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(Icons.broken_image),
                        );
                      },
                    )
                        : Image.file(
                      File(path),
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Icon(Icons.broken_image),
                        );
                      },
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 16,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          imagePaths.removeAt(index);
                        });
                      },
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.close,
                          size: 16,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: imagePaths.length >= 12 ? null : pickMoreImages,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text('Add more images (${imagePaths.length}/12)'),
        ),
      ],
    );
  }

  Widget buildVideoPreview() {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (videoPath.isEmpty)
            const Text('No video selected')
          else
            Row(
              children: const [
                Icon(Icons.check_circle, color: Colors.green),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Video attached successfully'),
                ),
              ],
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              ElevatedButton.icon(
                onPressed: pickVideo,
                icon: const Icon(Icons.video_library_outlined),
                label: Text(videoPath.isEmpty ? 'Add Video' : 'Replace Video'),
              ),
              const SizedBox(width: 12),
              if (videoPath.isNotEmpty)
                TextButton.icon(
                  onPressed: () {
                    setState(() {
                      videoPath = '';
                    });
                  },
                  icon: const Icon(Icons.delete, color: Colors.red),
                  label: const Text(
                    'Remove',
                    style: TextStyle(color: Colors.red),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget buildLocationPickerCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Exact Venue Location',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          if (selectedLatLng == null)
            const Text('No location selected yet')
          else
            Text(
              'Lat: ${selectedLatLng!.latitude.toStringAsFixed(6)} | Lng: ${selectedLatLng!.longitude.toStringAsFixed(6)}',
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: pickLocationOnMap,
              icon: const Icon(Icons.map_outlined),
              label: Text(
                selectedLatLng == null ? 'Pick on Map' : 'Change Location',
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    priceController.dispose();
    locationController.dispose();
    capacityController.dispose();
    descriptionController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
          ),
        ),
        child: const Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Edit Venue')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            children: [
              const Text(
                'Venue Images',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              buildImagesPreview(),
              const SizedBox(height: 20),
              const Text(
                'Venue Video',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),
              buildVideoPreview(),
              const SizedBox(height: 20),
              buildField('Venue Name', nameController),
              buildField('Price', priceController, type: TextInputType.number),
              buildField('Location / Area Name', locationController),
              buildLocationPickerCard(),
              const SizedBox(height: 16),
              buildField('Capacity', capacityController, type: TextInputType.number),
              buildField('Description', descriptionController, maxLines: 3),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: isSaving ? null : updateVenue,
                child: isSaving
                    ? const CircularProgressIndicator()
                    : const Text('Save Changes'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class LocationPickerScreen extends StatefulWidget {
  final LatLng? initialLocation;

  const LocationPickerScreen({
    super.key,
    this.initialLocation,
  });

  @override
  State<LocationPickerScreen> createState() => _LocationPickerScreenState();
}

class _LocationPickerScreenState extends State<LocationPickerScreen> {
  static const LatLng _defaultLocation = LatLng(31.9539, 35.9106);

  late LatLng selectedLocation;

  @override
  void initState() {
    super.initState();
    selectedLocation = widget.initialLocation ?? _defaultLocation;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick Venue Location'),
      ),
      body: Column(
        children: [
          Expanded(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: selectedLocation,
                zoom: 14,
              ),
              onTap: (LatLng tappedPoint) {
                setState(() {
                  selectedLocation = tappedPoint;
                });
              },
              markers: {
                Marker(
                  markerId: const MarkerId('venue_location'),
                  position: selectedLocation,
                ),
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context, selectedLocation);
                },
                icon: const Icon(Icons.check),
                label: const Text('Confirm Location'),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
