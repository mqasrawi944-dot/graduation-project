import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class AddVenueScreen extends StatefulWidget {
  const AddVenueScreen({super.key});

  @override
  State<AddVenueScreen> createState() => _AddVenueScreenState();
}

class _AddVenueScreenState extends State<AddVenueScreen> {
  final nameController = TextEditingController();
  final priceController = TextEditingController();
  final locationController = TextEditingController();
  final capacityController = TextEditingController();
  final descriptionController = TextEditingController();

  final ImagePicker _picker = ImagePicker();

  List<File> selectedImages = [];
  File? selectedVideo;
  LatLng? selectedLatLng;

  bool isLoading = false;

  Future<void> pickImages() async {
    final List<XFile> pickedFiles = await _picker.pickMultiImage(
      imageQuality: 80,
    );

    if (pickedFiles.isEmpty) return;

    final remainingSlots = 12 - selectedImages.length;

    if (remainingSlots <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('You can upload up to 12 images only')),
        );
      }
      return;
    }

    final filesToAdd = pickedFiles
        .take(remainingSlots)
        .map((x) => File(x.path))
        .toList();

    setState(() {
      selectedImages.addAll(filesToAdd);
    });

    if (pickedFiles.length > remainingSlots && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Only the first 12 images were added')),
      );
    }
  }

  Future<void> pickVideo() async {
    final XFile? pickedFile = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 2),
    );

    if (pickedFile != null) {
      setState(() {
        selectedVideo = File(pickedFile.path);
      });
    }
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

  Future<String> _copyFileToLocalFolder({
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

  Future<List<String>> saveImagesLocally(List<File> images) async {
    final List<String> localPaths = [];

    for (final image in images) {
      final path = await _copyFileToLocalFolder(
        sourceFile: image,
        folderName: 'venue_images',
      );
      localPaths.add(path);
    }

    return localPaths;
  }

  Future<String> saveVideoLocally(File videoFile) async {
    return await _copyFileToLocalFolder(
      sourceFile: videoFile,
      folderName: 'venue_videos',
    );
  }

  Future<void> saveVenue() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    if (nameController.text.isEmpty ||
        priceController.text.isEmpty ||
        locationController.text.isEmpty ||
        capacityController.text.isEmpty ||
        descriptionController.text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all fields')),
      );
      return;
    }

    if (selectedImages.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please upload at least one image')),
      );
      return;
    }

    if (selectedLatLng == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick the venue location on the map')),
      );
      return;
    }

    try {
      setState(() => isLoading = true);

      final imagePaths = await saveImagesLocally(selectedImages);
      String videoPath = '';

      if (selectedVideo != null) {
        videoPath = await saveVideoLocally(selectedVideo!);
      }

      await FirebaseFirestore.instance.collection('venues').add({
        'name': nameController.text.trim(),
        'price': double.tryParse(priceController.text.trim()) ?? 0,
        'location': locationController.text.trim(),
        'capacity': int.tryParse(capacityController.text.trim()) ?? 0,
        'description': descriptionController.text.trim(),
        'images': imagePaths,
        'image': imagePaths.first,
        'video': videoPath,
        'ownerId': user.uid,
        'status': 'pending',
        'createdAt': Timestamp.now(),
        'mediaMode': 'local',
        'latitude': selectedLatLng!.latitude,
        'longitude': selectedLatLng!.longitude,
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Venue submitted successfully ✅')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Save failed: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => isLoading = false);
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
    if (selectedImages.isEmpty) {
      return GestureDetector(
        onTap: pickImages,
        child: Container(
          height: 180,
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
              Text('Tap to upload up to 12 images'),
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
            itemCount: selectedImages.length,
            itemBuilder: (context, index) {
              return Stack(
                children: [
                  Container(
                    width: 110,
                    margin: const EdgeInsets.only(right: 12),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      image: DecorationImage(
                        image: FileImage(selectedImages[index]),
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  Positioned(
                    top: 4,
                    right: 16,
                    child: InkWell(
                      onTap: () {
                        setState(() {
                          selectedImages.removeAt(index);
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
          onPressed: selectedImages.length >= 12 ? null : pickImages,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text('Add more images (${selectedImages.length}/12)'),
        ),
      ],
    );
  }

  Widget buildVideoPreview() {
    return GestureDetector(
      onTap: pickVideo,
      child: Container(
        height: 80,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.grey.shade300),
        ),
        child: Center(
          child: selectedVideo == null
              ? const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.video_library_outlined),
              SizedBox(height: 6),
              Text('Tap to upload one video'),
            ],
          )
              : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.check_circle, color: Colors.green),
              SizedBox(width: 8),
              Text('Video selected successfully'),
            ],
          ),
        ),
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
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(title: const Text('Add Venue')),
        body: Padding(
          padding: const EdgeInsets.all(16),
          child: ListView(
            children: [
              const Text(
                'Venue Images',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 10),
              buildImagesPreview(),
              const SizedBox(height: 20),
              const Text(
                'Venue Video',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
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
                onPressed: isLoading ? null : saveVenue,
                child: isLoading
                    ? const CircularProgressIndicator()
                    : const Text('Submit Venue'),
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
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFFF5F2FF), Color(0xFFEAF6FF)],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Pick Venue Location'),
        ),
        body: Column(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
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
                    myLocationButtonEnabled: false,
                    zoomControlsEnabled: true,
                    mapToolbarEnabled: false,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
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
      ),
    );
  }
}
