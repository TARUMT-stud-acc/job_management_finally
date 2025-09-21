import 'package:flutter/material.dart';
import 'profile_page.dart';
import 'supabase_config.dart';

class PartDetailView extends StatefulWidget {
  final Map<String, dynamic> partData;
  final bool initialCheckboxState;
  final Function(bool)? onCheckboxChanged;
  final bool isStatusFinal;

  const PartDetailView({
    super.key,
    required this.partData,
    this.initialCheckboxState = false,
    this.onCheckboxChanged,
    this.isStatusFinal = false,
  });

  @override
  State<PartDetailView> createState() => _PartDetailViewState();
}

class _PartDetailViewState extends State<PartDetailView> {
  bool _isChecked = false;
  int _currentImageIndex = 0;
  late PageController _pageController;
  int _currentIndex = 0; // For bottom navigation
  List<String> _partImages = [];
  bool _isLoadingImages = true;

  @override
  void initState() {
    super.initState();
    _pageController = PageController();
    _isChecked = widget.initialCheckboxState;
    _loadPartImages();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  // Load multiple images for the part from Supabase
  Future<void> _loadPartImages() async {
    setState(() {
      _isLoadingImages = true;
    });

    try {
      final partId = widget.partData['part_id']?.toString();
      if (partId != null && partId.isNotEmpty) {
        print('Loading images for part ID: $partId');
        final imageUrls = await PartImageService.getPartImageUrls(partId);
        setState(() {
          _partImages = imageUrls;
          _isLoadingImages = false;
        });
        print('Loaded ${imageUrls.length} images from part_images table');
      } else {
        // Fallback to single image if no part ID
        _loadFallbackImage();
      }
    } catch (e) {
      print('Error loading part images: $e');
      _loadFallbackImage();
    }
  }

  // Fallback to single image from part data
  void _loadFallbackImage() {
    final imagePath = widget.partData['image_path'];
    if (imagePath != null && imagePath.toString().isNotEmpty) {
      String imageUrl;

      // Check if it's already a full URL or just a filename
      if (imagePath.toString().startsWith('http')) {
        imageUrl = imagePath.toString();
      } else {
        // Use Supabase client to get proper URL instead of manual construction
        imageUrl = SupabaseConfig.client.storage
            .from('parts')
            .getPublicUrl(imagePath.toString());
      }

      setState(() {
        _partImages = [imageUrl];
        _isLoadingImages = false;
      });

      print('Loaded fallback image: $imageUrl');
    } else {
      // If no image_path, try to find image based on part name
      final partName = widget.partData['part_name']?.toString() ??
                       widget.partData['name']?.toString() ?? '';

      if (partName.isNotEmpty) {
        // Try to match with known part images in your bucket
        final imageUrl = _getPartImageFromName(partName);
        if (imageUrl != null) {
          setState(() {
            _partImages = [imageUrl];
            _isLoadingImages = false;
          });
          print('Loaded image by name match: $imageUrl');
          return;
        }
      }

      setState(() {
        _partImages = [];
        _isLoadingImages = false;
      });
      print('No image found for part');
    }
  }

  // Helper method to get image URL based on part name
  String? _getPartImageFromName(String partName) {
    final cleanName = partName.toLowerCase().trim();

    print('Part Detail View - Checking part name: "$cleanName"');

    // Comprehensive mapping of part names to your actual image files in the parts bucket

    // Brake-related parts
    if (cleanName.contains('brake') ||
        cleanName.contains('pad') ||
        cleanName.contains('brembo') ||
        cleanName.contains('disc')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('BremboBrakePad1.webp');
      print('Part Detail View - Matched brake part, returning: $imageUrl');
      return imageUrl;
    }

    // Filter-related parts
    if (cleanName.contains('filter') ||
        cleanName.contains('air filter') ||
        cleanName.contains('oil filter') ||
        cleanName.contains('fuel filter') ||
        cleanName.contains('cabin filter')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('filter_placeholder.webp');
      print('Part Detail View - Matched filter part, returning: $imageUrl');
      return imageUrl;
    }

    // Spring and suspension parts
    if (cleanName.contains('spring') ||
        cleanName.contains('suspension') ||
        cleanName.contains('shock') ||
        cleanName.contains('strut')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('spring_placeholder.webp');
      print('Part Detail View - Matched suspension part, returning: $imageUrl');
      return imageUrl;
    }

    // Oil and fluid-related parts
    if (cleanName.contains('oil') ||
        cleanName.contains('lubricant') ||
        cleanName.contains('fluid') ||
        cleanName.contains('grease')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('oil_placeholder.webp');
      print('Part Detail View - Matched oil/fluid part, returning: $imageUrl');
      return imageUrl;
    }

    // Coolant and temperature parts
    if (cleanName.contains('coolant') ||
        cleanName.contains('radiator') ||
        cleanName.contains('thermostat') ||
        cleanName.contains('water pump')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('coolant_placeholder.webp');
      print('Part Detail View - Matched coolant part, returning: $imageUrl');
      return imageUrl;
    }

    // Spark plugs and ignition parts
    if (cleanName.contains('spark') ||
        cleanName.contains('plug') ||
        cleanName.contains('ignition') ||
        cleanName.contains('coil')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('spark_plug_placeholder.webp');
      print('Part Detail View - Matched ignition part, returning: $imageUrl');
      return imageUrl;
    }

    // Belts and timing parts
    if (cleanName.contains('belt') ||
        cleanName.contains('timing') ||
        cleanName.contains('chain') ||
        cleanName.contains('tensioner')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('belt_placeholder.webp');
      print('Part Detail View - Matched belt/timing part, returning: $imageUrl');
      return imageUrl;
    }

    // Exhaust parts
    if (cleanName.contains('exhaust') ||
        cleanName.contains('muffler') ||
        cleanName.contains('catalytic') ||
        cleanName.contains('pipe')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('exhaust_placeholder.webp');
      print('Part Detail View - Matched exhaust part, returning: $imageUrl');
      return imageUrl;
    }

    // Battery and electrical parts
    if (cleanName.contains('battery') ||
        cleanName.contains('alternator') ||
        cleanName.contains('starter') ||
        cleanName.contains('electrical')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('electrical_placeholder.webp');
      print('Part Detail View - Matched electrical part, returning: $imageUrl');
      return imageUrl;
    }

    // Tire and wheel parts
    if (cleanName.contains('tire') ||
        cleanName.contains('wheel') ||
        cleanName.contains('rim') ||
        cleanName.contains('hub')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('tire_placeholder.webp');
      print('Part Detail View - Matched tire/wheel part, returning: $imageUrl');
      return imageUrl;
    }

    // Default fallback - use the brake pad image as a generic automotive part image
    if (cleanName.isNotEmpty) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('BremboBrakePad1.webp');
      print('Part Detail View - Using fallback brake pad image for: $cleanName, URL: $imageUrl');
      return imageUrl;
    }

    print('Part Detail View - No image found for: $cleanName');
    return null;
  }

  // Generate multiple icons for scrolling demonstration
  List<IconData> _getPartIcons(String partName) {
    if (partName.toLowerCase().contains('brake')) {
      return [Icons.disc_full, Icons.car_repair, Icons.build, Icons.settings];
    } else if (partName.toLowerCase().contains('filter')) {
      return [Icons.filter_alt, Icons.air, Icons.water_drop, Icons.settings];
    } else if (partName.toLowerCase().contains('spring')) {
      return [Icons.settings_input_component, Icons.tune, Icons.build, Icons.precision_manufacturing];
    } else if (partName.toLowerCase().contains('oil')) {
      return [Icons.oil_barrel, Icons.water_drop, Icons.local_gas_station, Icons.settings];
    } else if (partName.toLowerCase().contains('coolant')) {
      return [Icons.thermostat, Icons.ac_unit, Icons.device_thermostat, Icons.settings];
    }
    return [Icons.settings, Icons.build, Icons.precision_manufacturing, Icons.car_repair];
  }

  // Build image widget for multiple images - Updated to show full rectangular images
  Widget _buildPartImage(String imageUrl, int index) {
    print('PartDetailView _buildPartImage called with URL: $imageUrl, index: $index');

    return Container(
      width: double.infinity,
      height: 200,
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16), // Changed from circle to rounded rectangle
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 2,
        ),
      ),
      child: ClipRRect( // Changed from ClipOval to ClipRRect for rectangular clipping
        borderRadius: BorderRadius.circular(14), // Slightly smaller radius for border
        child: imageUrl.isNotEmpty
            ? Image.network(
                imageUrl,
                fit: BoxFit.contain, // Changed from cover to contain to show full image
                width: double.infinity,
                height: double.infinity,
                loadingBuilder: (context, child, loadingProgress) {
                  if (loadingProgress == null) {
                    print('PartDetailView Image loaded successfully: $imageUrl');
                    return child;
                  }
                  print('PartDetailView Loading image: ${loadingProgress.cumulativeBytesLoaded}/${loadingProgress.expectedTotalBytes}');
                  return Center(
                    child: CircularProgressIndicator(
                      value: loadingProgress.expectedTotalBytes != null
                          ? loadingProgress.cumulativeBytesLoaded /
                            loadingProgress.expectedTotalBytes!
                          : null,
                      strokeWidth: 2,
                      valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
                    ),
                  );
                },
                errorBuilder: (context, error, stackTrace) {
                  // Log the error for debugging
                  print('PartDetailView ERROR loading image $imageUrl: $error');
                  print('PartDetailView Stack trace: $stackTrace');
                  // Fallback to icon if image fails to load
                  return Center(
                    child: Icon(
                      _getPartIcons(widget.partData['part_name']?.toString() ?? 'Unknown Part')[
                          index.clamp(0, _getPartIcons(widget.partData['part_name']?.toString() ?? 'Unknown Part').length - 1)
                      ],
                      color: const Color(0xFF64748B),
                      size: 80,
                    ),
                  );
                },
              )
            : Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      _getPartIcons(widget.partData['part_name']?.toString() ?? 'Unknown Part')[
                          index.clamp(0, _getPartIcons(widget.partData['part_name']?.toString() ?? 'Unknown Part').length - 1)
                      ],
                      color: const Color(0xFF64748B),
                      size: 80,
                    ),
                    Text(
                      'No URL',
                      style: TextStyle(fontSize: 10, color: Colors.red),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  // Build the image gallery section
  Widget _buildImageGallery() {
    if (_isLoadingImages) {
      return Container(
        height: 250,
        child: Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
          ),
        ),
      );
    }

    if (_partImages.isEmpty) {
      return Container(
        height: 250,
        child: Center(
          child: _buildPartImage('', 0),
        ),
      );
    }

    if (_partImages.length == 1) {
      return Container(
        height: 250,
        child: Center(
          child: _buildPartImage(_partImages[0], 0),
        ),
      );
    }

    // Multiple images - show gallery with page indicators
    return Column(
      children: [
        Container(
          height: 200,
          child: PageView.builder(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() {
                _currentImageIndex = index;
              });
            },
            itemCount: _partImages.length,
            itemBuilder: (context, index) {
              return Center(
                child: _buildPartImage(_partImages[index], index),
              );
            },
          ),
        ),
        SizedBox(height: 16),
        // Page indicators
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_partImages.length, (index) {
            return Container(
              margin: EdgeInsets.symmetric(horizontal: 4),
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _currentImageIndex == index
                    ? Color(0xFF193475)
                    : Color(0xFFE2E8F0),
              ),
            );
          }),
        ),
        SizedBox(height: 8),
        // Image counter
        Text(
          '${_currentImageIndex + 1} of ${_partImages.length}',
          style: TextStyle(
            color: Color(0xFF64748B),
            fontSize: 12,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Safe data extraction with null checks and proper defaults
    final partName = widget.partData['part_name']?.toString() ??
                     widget.partData['name']?.toString() ?? 'Unknown Part';
    final brand = widget.partData['brand']?.toString() ?? 'Unknown Brand';
    final sku = widget.partData['sku']?.toString() ??
               widget.partData['sku_number']?.toString() ??
               'Unknown SKU';
    final quantity = widget.partData['quantity'] is int ? widget.partData['quantity'] as int :
                     int.tryParse(widget.partData['quantity']?.toString() ?? '1') ?? 1;
    final description = widget.partData['description']?.toString() ?? _getPartDescription(partName);
    final carType = widget.partData['car_type']?.toString() ?? 'Honda';
    final manufacturer = widget.partData['manufacturer']?.toString() ?? 'Mahle Anand Filter Systems Limited';
    final countryOfManufacture = widget.partData['country_of_manufacture']?.toString() ?? 'Malaysia';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF193475).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new,
              color: Color(0xFF193475),
              size: 18,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        title: const Text(
          'Part Details',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // Part Image Gallery Section
            Container(
              width: double.infinity,
              margin: const EdgeInsets.all(20),
              padding: const EdgeInsets.all(40),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _buildImageGallery(),
            ),

            // Product Information
            Container(
              width: double.infinity,
              margin: const EdgeInsets.symmetric(horizontal: 20),
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    partName,
                    style: const TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    brand,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'SKU No: $sku',
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  const SizedBox(height: 24),
                  const Text(
                    'Descriptions',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF193475),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    description,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                      height: 1.5,
                    ),
                  ),
                  const SizedBox(height: 24),
                  _buildDetailRow('Car Type:', carType),
                  const SizedBox(height: 12),
                  _buildDetailRow('Manufacturer:', manufacturer),
                  const SizedBox(height: 12),
                  _buildDetailRow('Country of Manufacturer:', countryOfManufacture),
                ],
              ),
            ),

            const SizedBox(height: 20),
          ],
        ),
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Quantity and Checkbox Section
          Container(
            padding: const EdgeInsets.all(20),
            decoration: const BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20),
                topRight: Radius.circular(20),
              ),
            ),
            child: SafeArea(
              bottom: false,
              child: Row(
                children: [
                  const Text(
                    'Total Quantity',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF193475),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$quantity piece(s)',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  // Checkbox
                  if (!widget.isStatusFinal) ...[
                    Transform.scale(
                      scale: 1.2,
                      child: Checkbox(
                        value: _isChecked,
                        onChanged: (value) {
                          setState(() {
                            _isChecked = value ?? false;
                          });
                          if (widget.onCheckboxChanged != null) {
                            widget.onCheckboxChanged!(_isChecked);
                          }
                        },
                        activeColor: const Color(0xFF10B981),
                        checkColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(4),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          // Bottom Navigation Bar
          _buildBottomNavBar(),
        ],
      ),
    );
  }

  Widget _buildBottomNavBar() {
    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x1A000000),
            blurRadius: 10,
            offset: Offset(0, -2),
          ),
        ],
      ),
      child: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
          if (index == 0) {
            Navigator.of(context).popUntil((route) => route.isFirst);
          } else if (index == 1) {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => const ProfilePage(),
              ),
            );
          }
        },
        type: BottomNavigationBarType.fixed,
        backgroundColor: Colors.white,
        selectedItemColor: const Color(0xFF193475),
        unselectedItemColor: const Color(0xFF94A3B8),
        elevation: 0,
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profile',
          ),
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF64748B),
            ),
          ),
        ),
      ],
    );
  }

  String _getPartDescription(String partName) {
    if (partName.toLowerCase().contains('brake')) {
      return 'High-performance brake disc designed for superior stopping power and heat dissipation. Manufactured to OEM specifications for optimal safety and reliability.';
    } else if (partName.toLowerCase().contains('filter')) {
      return 'Premium quality filter designed to provide maximum protection for your engine. Features advanced filtration technology for extended engine life.';
    } else if (partName.toLowerCase().contains('spring')) {
      return 'Precision-engineered replacement spring designed for optimal suspension performance. Provides excellent ride comfort and handling characteristics.';
    } else if (partName.toLowerCase().contains('oil')) {
      return 'High-quality oil filter designed to remove contaminants and protect your engine. Features advanced filtration media for superior performance.';
    } else if (partName.toLowerCase().contains('coolant')) {
      return 'Professional-grade coolant control valve designed for precise temperature regulation. Ensures optimal engine operating temperature.';
    }
    return 'Bosch Super 4 Spark Plugs deliver smoother acceleration, top fuel economy and ultimate engine performance. Bosch Super 4 Spark Plugs reach self-cleaning temperatures faster for quicker starts, smoother acceleration and increased fuel efficiency.';
  }
}
