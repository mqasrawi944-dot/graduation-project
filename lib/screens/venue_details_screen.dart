import 'dart:io';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';

import 'booking_screen.dart';
import 'register_screen.dart';

class VenueDetailsScreen extends StatefulWidget {
  final String imageUrl;
  final String title;
  final String location;
  final String price;
  final double rating;
  final double latitude;
  final double longitude;

  final String venueId;
  final String ownerId;

  final List<String> images;
  final String video;
  final String mediaMode;
  final String description;

  const VenueDetailsScreen({
    super.key,
    required this.imageUrl,
    required this.title,
    required this.location,
    required this.price,
    required this.rating,
    required this.latitude,
    required this.longitude,
    required this.venueId,
    required this.ownerId,
    required this.description,
    this.images = const [],
    this.video = '',
    this.mediaMode = 'local',
  });

  @override
  State<VenueDetailsScreen> createState() => _VenueDetailsScreenState();
}

class _VenueDetailsScreenState extends State<VenueDetailsScreen> {
  int currentImageIndex = 0;
  VideoPlayerController? _videoController;
  bool isVideoReady = false;

  List<String> get galleryImages {
    if (widget.images.isNotEmpty) return widget.images;
    if (widget.imageUrl.isNotEmpty) return [widget.imageUrl];
    return [];
  }

  LatLng get venueLatLng => LatLng(widget.latitude, widget.longitude);

  @override
  void initState() {
    super.initState();
    _initVideo();
  }

  @override
  void dispose() {
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _initVideo() async {
    if (widget.video.isEmpty) return;

    try {
      if (_isNetworkPath(widget.video)) {
        _videoController = VideoPlayerController.networkUrl(Uri.parse(widget.video));
      } else {
        _videoController = VideoPlayerController.file(File(widget.video));
      }

      await _videoController!.initialize();
      await _videoController!.setLooping(true);

      if (mounted) {
        setState(() {
          isVideoReady = true;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          isVideoReady = false;
        });
      }
    }
  }

  Future<void> openGoogleMaps() async {
    final Uri url = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${widget.latitude},${widget.longitude}',
    );

    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  void handleBooking(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => const RegisterScreen(),
        ),
      );
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => BookingScreen(
          venueName: widget.title,
          venueId: widget.venueId,
          ownerId: widget.ownerId,
          price: double.tryParse(widget.price.replaceAll('JOD ', '').trim()) ?? 0,
        ),
      ),
    );
  }

  bool _isNetworkPath(String path) {
    return path.startsWith('http://') || path.startsWith('https://');
  }

  Widget buildMainImage(String path) {
    if (path.isEmpty) {
      return Container(
        height: 220,
        width: double.infinity,
        color: Colors.grey.shade300,
        child: const Center(
          child: Icon(Icons.image_not_supported, size: 40),
        ),
      );
    }

    if (_isNetworkPath(path)) {
      return Image.network(
        path,
        height: 220,
        width: double.infinity,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            height: 220,
            width: double.infinity,
            color: Colors.grey.shade300,
            child: const Center(
              child: Icon(Icons.broken_image, size: 40),
            ),
          );
        },
      );
    }

    return Image.file(
      File(path),
      height: 220,
      width: double.infinity,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) {
        return Container(
          height: 220,
          width: double.infinity,
          color: Colors.grey.shade300,
          child: const Center(
            child: Icon(Icons.broken_image, size: 40),
          ),
        );
      },
    );
  }

  Widget buildThumbnail(String path, int index) {
    final isSelected = currentImageIndex == index;

    Widget imageWidget;

    if (_isNetworkPath(path)) {
      imageWidget = Image.network(
        path,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade300,
            child: const Icon(Icons.broken_image),
          );
        },
      );
    } else {
      imageWidget = Image.file(
        File(path),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) {
          return Container(
            color: Colors.grey.shade300,
            child: const Icon(Icons.broken_image),
          );
        },
      );
    }

    return GestureDetector(
      onTap: () {
        setState(() {
          currentImageIndex = index;
        });
      },
      child: Container(
        width: 75,
        height: 75,
        margin: const EdgeInsets.only(right: 10),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected ? const Color(0xFF1F3C88) : Colors.transparent,
            width: 2,
          ),
        ),
        child: imageWidget,
      ),
    );
  }

  Widget buildVideoSection() {
    if (widget.video.isEmpty) {
      return const SizedBox.shrink();
    }

    if (!isVideoReady || _videoController == null) {
      return Container(
        height: 220,
        width: double.infinity,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: Text('Video could not be loaded'),
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: AspectRatio(
            aspectRatio: _videoController!.value.aspectRatio,
            child: VideoPlayer(_videoController!),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            ElevatedButton.icon(
              onPressed: () {
                setState(() {
                  if (_videoController!.value.isPlaying) {
                    _videoController!.pause();
                  } else {
                    _videoController!.play();
                  }
                });
              },
              icon: Icon(
                _videoController!.value.isPlaying ? Icons.pause : Icons.play_arrow,
              ),
              label: Text(
                _videoController!.value.isPlaying ? 'Pause Video' : 'Play Video',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget buildLiveMap() {
    return SizedBox(
      height: 220,
      width: double.infinity,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: GoogleMap(
          initialCameraPosition: CameraPosition(
            target: venueLatLng,
            zoom: 15,
          ),
          markers: {
            Marker(
              markerId: const MarkerId('venue_location'),
              position: venueLatLng,
            ),
          },
          myLocationButtonEnabled: false,
          zoomControlsEnabled: true,
          mapToolbarEnabled: false,
          liteModeEnabled: false,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final images = galleryImages;
    final mainImage = images.isNotEmpty ? images[currentImageIndex] : '';

    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Color(0xFFF5F2FF),
            Color(0xFFEAF6FF),
          ],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          title: const Text('Venue Details'),
        ),
        body: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              buildMainImage(mainImage),
              if (images.length > 1)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: SizedBox(
                    height: 75,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: images.length,
                      itemBuilder: (context, index) {
                        return buildThumbnail(images[index], index);
                      },
                    ),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1F3C88),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      widget.location,
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.star, color: Colors.amber),
                        const SizedBox(width: 4),
                        Text(widget.rating.toString()),
                        const Spacer(),
                        Text(
                          widget.price,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'Description',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      widget.description.trim().isEmpty
                          ? 'No description available'
                          : widget.description,
                      style: const TextStyle(
                        fontSize: 14,
                        color: Colors.black87,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 24),
                    if (widget.video.isNotEmpty) ...[
                      const Text(
                        'Venue Video',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 18,
                        ),
                      ),
                      const SizedBox(height: 12),
                      buildVideoSection(),
                      const SizedBox(height: 24),
                    ],
                    const Text(
                      'Location',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    const SizedBox(height: 12),
                    buildLiveMap(),
                    const SizedBox(height: 16),
                    SizedBox(
                      width: double.infinity,
                      child: OutlinedButton.icon(
                        onPressed: openGoogleMaps,
                        icon: const Icon(Icons.map),
                        label: const Text('Open in Google Maps'),
                      ),
                    ),
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: () => handleBooking(context),
                        child: const Text('Book Now'),
                      ),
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
