import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'dart:io';
import 'dart:ui' as ui;
import 'supabase_config.dart';
import 'custom_painters.dart';
import 'dart:typed_data';
import 'home_page.dart';
import 'profile_page.dart';

class DeliveryConfirmationPage extends StatefulWidget {
  final Map<String, dynamic> orderData;
  final String orderNumber;

  const DeliveryConfirmationPage({
    super.key,
    required this.orderData,
    required this.orderNumber,
  });

  @override
  State<DeliveryConfirmationPage> createState() => _DeliveryConfirmationPageState();
}

class _DeliveryConfirmationPageState extends State<DeliveryConfirmationPage>
    with TickerProviderStateMixin {

  late AnimationController _slideController;
  late AnimationController _successController;
  late AnimationController _failedController;
  late AnimationController _pulseController;
  late AnimationController _shimmerController;
  late AnimationController _confettiController;
  late AnimationController _photoGuideController;
  late AnimationController _detailsController;
  late Animation<double> _slideAnimation;
  late Animation<double> _successAnimation;
  late Animation<double> _failedAnimation;
  late Animation<double> _pulseAnimation;
  late Animation<double> _shimmerAnimation;
  late Animation<double> _confettiAnimation;
  late Animation<double> _photoGuideAnimation;
  late Animation<double> _detailsAnimation;

  bool _showSignatureDialog = false;
  bool _showPhotoDialog = false;
  bool _showCustomReasonDialogFlag = false;
  bool _deliveryConfirmed = false;
  bool _deliveryFailed = false;
  bool _isLoading = false;
  bool _signatureCaptured = false;
  bool _isCapturingPhoto = false;
  bool _detailsExpanded = false;
  String _orderStatus = 'Completed';
  String _failureReason = 'Wrong Address';
  String _customFailureReason = '';
  List<Offset> _signaturePoints = [];
  ui.Image? _signaturePreview;
  final TextEditingController _notesController = TextEditingController();
  final TextEditingController _customReasonController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  // Add order details loading capability like delivery_status.dart
  Map<String, dynamic>? _orderDetails;
  bool _isLoadingOrderDetails = false;
  Map<String, dynamic>? _currentMechanic;

  // Bottom navigation bar state
  int _currentIndex = 0;

  // Photo management
  final ImagePicker _picker = ImagePicker();
  List<PhotoItem> _photos = [];
  String _selectedPhotoCategory = 'Parts Delivered';
  final List<String> _photoCategories = [
    'Parts Delivered',
    'Installation Location',
    'Damage (if any)',
  ];

  // Photo categories for failed deliveries (only damage-related)
  final List<String> _failedPhotoCategories = [
    'Damage (if any)',
  ];

  // Get appropriate photo categories based on delivery status
  List<String> get _currentPhotoCategories {
    return _orderStatus == 'Failed' ? _failedPhotoCategories : _photoCategories;
  }

  // Smart notes - reduced to only 3 options
  final List<String> _noteTemplates = [
    'Delivered to main entrance',
    'Left with security guard',
    'Customer not available, left at door'
  ];
  String _selectedTemplate = '';

  @override
  void initState() {
    super.initState();

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );
    _successController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _failedController = AnimationController(
      duration: const Duration(milliseconds: 800),
      vsync: this,
    );
    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 2000), // Slower animation
      vsync: this,
    )..repeat(reverse: true);
    _shimmerController = AnimationController(
      duration: const Duration(milliseconds: 1200),
      vsync: this,
    )..repeat();
    _confettiController = AnimationController(
      duration: const Duration(milliseconds: 2000),
      vsync: this,
    );
    _photoGuideController = AnimationController(
      duration: const Duration(milliseconds: 2500), // Much slower
      vsync: this,
    )..repeat(reverse: true);
    _detailsController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );
    _successAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _successController, curve: Curves.elasticOut),
    );
    _failedAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _failedController, curve: Curves.elasticOut),
    );
    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate( // Smaller scale change
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _shimmerAnimation = Tween<double>(begin: -2.0, end: 2.0).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.linear),
    );
    _confettiAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _confettiController, curve: Curves.easeOut),
    );
    _photoGuideAnimation = Tween<double>(begin: 0.95, end: 1.0).animate( // Much smaller scale change
      CurvedAnimation(parent: _photoGuideController, curve: Curves.easeInOut),
    );
    _detailsAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _detailsController, curve: Curves.easeInOut),
    );

    // Load order details on initialization
    _loadOrderDetails();
    _loadCurrentMechanic();
  }

  // Add order details loading method like delivery_status.dart
  Future<void> _loadOrderDetails() async {
    setState(() {
      _isLoadingOrderDetails = true;
    });

    try {
      final orderNumber = widget.orderNumber;
      final details = await DeliveryService.getOrderDetails(orderNumber);

      print('=== DELIVERY CONFIRMATION DEBUG ===');
      print('Order details keys: ${details?.keys.toList()}');
      print('parts_to_deliver: ${details?['parts_to_deliver']}');
      print('order_parts: ${details?['order_parts']}');
      print('order_parts_details: ${details?['order_parts_details']}');

      if (details != null && mounted) {
        setState(() {
          _orderDetails = details;
          _isLoadingOrderDetails = false;
        });
      }
    } catch (e) {
      print('Error loading order details: $e');
      setState(() {
        _isLoadingOrderDetails = false;
      });
    }
  }

  // New method to load current mechanic data
  Future<void> _loadCurrentMechanic() async {
    try {
      final mechanicData = await AuthService.getCurrentMechanic();

      print('=== CURRENT MECHANIC DEBUG ===');
      print('Mechanic data: $mechanicData');

      if (mechanicData != null && mounted) {
        setState(() {
          _currentMechanic = mechanicData;
        });
      }
    } catch (e) {
      print('Error loading mechanic data: $e');
    }
  }

  @override
  void dispose() {
    _slideController.dispose();
    _successController.dispose();
    _failedController.dispose();
    _pulseController.dispose();
    _shimmerController.dispose();
    _confettiController.dispose();
    _photoGuideController.dispose();
    _detailsController.dispose();
    _notesController.dispose();
    _customReasonController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _toggleDetails() {
    setState(() {
      _detailsExpanded = !_detailsExpanded;
    });
    if (_detailsExpanded) {
      _detailsController.forward();
    } else {
      _detailsController.reverse();
    }
  }

  void _showSignaturePopup() {
    setState(() {
      _showSignatureDialog = true;
    });
    _slideController.forward();
  }

  void _hideSignaturePopup() {
    _slideController.reverse().then((_) {
      setState(() {
        _showSignatureDialog = false;
      });
    });
  }

  void _showPhotoCapture() {
    setState(() {
      _showPhotoDialog = true;
    });
    _slideController.forward();
  }

  void _hidePhotoCapture() {
    _slideController.reverse().then((_) {
      setState(() {
        _showPhotoDialog = false;
      });
    });
  }

  void _showCustomReasonDialog() {
    setState(() {
      _showCustomReasonDialogFlag = true;
    });
    _slideController.forward();
  }

  void _hideCustomReasonDialog() {
    _slideController.reverse().then((_) {
      setState(() {
        _showCustomReasonDialogFlag = false;
      });
    });
  }

  Future<void> _capturePhoto({ImageSource source = ImageSource.camera}) async {
    setState(() {
      _isCapturingPhoto = true;
    });

    try {
      final XFile? photo = await _picker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1920,
        maxHeight: 1080,
      );

      if (photo != null) {
        // Photo quality check
        final File photoFile = File(photo.path);
        final int fileSize = await photoFile.length();

        if (fileSize < 50000) { // Less than 50KB might be too low quality
          _showSnackBar('Photo quality too low. Please retake.', isError: true);
          return;
        }

        final PhotoItem newPhoto = PhotoItem(
          file: photoFile,
          category: _selectedPhotoCategory,
          timestamp: DateTime.now(),
        );

        setState(() {
          _photos.add(newPhoto);
        });

        _hidePhotoCapture();
        _showSnackBar('Photo captured successfully!');
      }
    } catch (e) {
      _showSnackBar('Failed to capture photo: $e', isError: true);
    } finally {
      setState(() {
        _isCapturingPhoto = false;
      });
    }
  }

  void _removePhoto(int index) {
    setState(() {
      _photos.removeAt(index);
    });
  }

  void _saveSignature() async {
    if (_signaturePoints.isNotEmpty) {
      setState(() {
        _isLoading = true;
      });

      // Create signature preview
      await _generateSignaturePreview();

      await Future.delayed(const Duration(milliseconds: 500));

      setState(() {
        _signatureCaptured = true;
        _isLoading = false;
      });

      _hideSignaturePopup();
      _showSnackBar('Signature captured successfully!');
    }
  }

  Future<void> _generateSignaturePreview() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = const Size(300, 150);

    // White background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.white,
    );

    // Draw signature
    Paint paint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    Path path = Path();
    for (int i = 0; i < _signaturePoints.length; i++) {
      if (_signaturePoints[i] != Offset.infinite) {
        // Scale points to fit preview size
        final scaledPoint = Offset(
          _signaturePoints[i].dx * 0.5,
          _signaturePoints[i].dy * 0.5,
        );

        if (i == 0 || (i > 0 && _signaturePoints[i - 1] == Offset.infinite)) {
          path.moveTo(scaledPoint.dx, scaledPoint.dy);
        } else {
          path.lineTo(scaledPoint.dx, scaledPoint.dy);
        }
      }
    }

    canvas.drawPath(path, paint);

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.width.toInt(), size.height.toInt());
    setState(() {
      _signaturePreview = img;
    });
  }

  void _clearSignature() {
    setState(() {
      _signaturePoints.clear();
      _signaturePreview = null;
    });
  }

  void _eraseSignature(Offset point, double radius) {
    setState(() {
      _signaturePoints.removeWhere((sigPoint) {
        if (sigPoint == Offset.infinite) return false;
        return (sigPoint - point).distance <= radius;
      });
    });
  }

  void _applyNoteTemplate(String template) {
    _notesController.text = template;
    setState(() {
      _selectedTemplate = template;
    });
  }

  void _submitReport() async {
    setState(() {
      _isLoading = true;
    });

    try {
      String notes = _notesController.text.trim();
      String finalFailureReason = _failureReason == 'Other' ? _customFailureReason : _failureReason;

      print('Starting submission with status: $_orderStatus');
      print('Signature points count: ${_signaturePoints.length}');
      print('Photos count: ${_photos.length}');

      if (_orderStatus == 'Failed') {
        // Validation checks for failed delivery
        if (!_signatureCaptured) {
          setState(() {
            _isLoading = false;
          });
          _showSignaturePopup();
          return;
        }

        if (_photos.isEmpty) {
          setState(() {
            _isLoading = false;
          });
          _showSnackBar('Please add at least one photo for documentation.', isError: true);
          return;
        }

        if (_failureReason == 'Other' && _customFailureReason.isEmpty) {
          setState(() {
            _isLoading = false;
          });
          _showSnackBar('Please specify the failure reason.', isError: true);
          return;
        }

        print('Saving failed delivery proof...');

        // Save delivery proof for failed delivery
        final success = await DeliveryService.saveDeliveryProof(
          orderNumber: widget.orderNumber,
          status: 'failed',
          signaturePoints: _signaturePoints.isNotEmpty ? _signaturePoints : null,
          notes: notes.isNotEmpty ? notes : null,
          failureReason: finalFailureReason,
          photos: _photos.isNotEmpty ? _photos : null,
        );

        if (success) {
          print('Failed delivery saved successfully');
          setState(() {
            _deliveryFailed = true;
            _isLoading = false;
          });
          _failedController.forward();
        } else {
          throw Exception('Failed to submit failure report');
        }
      } else {
        // Validation for successful delivery
        if (!_signatureCaptured) {
          setState(() {
            _isLoading = false;
          });
          _showSignaturePopup();
          return;
        }

        if (_photos.isEmpty) {
          setState(() {
            _isLoading = false;
          });
          _showSnackBar('Please add at least one photo for documentation.', isError: true);
          return;
        }

        print('Saving completed delivery proof...');

        // Save delivery proof for completed delivery
        final success = await DeliveryService.saveDeliveryProof(
          orderNumber: widget.orderNumber,
          status: 'delivered',
          signaturePoints: _signaturePoints.isNotEmpty ? _signaturePoints : null,
          notes: notes.isNotEmpty ? notes : null,
          photos: _photos.isNotEmpty ? _photos : null,
        );

        if (success) {
          print('Completed delivery saved successfully');
          setState(() {
            _deliveryConfirmed = true;
            _isLoading = false;
          });
          _successController.forward();
          _confettiController.forward();
        } else {
          throw Exception('Failed to complete delivery');
        }
      }
    } catch (e) {
      print('Error in _submitReport: $e');
      setState(() {
        _isLoading = false;
      });
      _showSnackBar('Error: ${e.toString()}', isError: true);
    }
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFEF4444) : const Color(0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          // Main Content
          Scrollbar(
            controller: _scrollController,
            thumbVisibility: true,
            trackVisibility: true,
            thickness: 4,
            radius: const Radius.circular(2),
            child: CustomScrollView(
              controller: _scrollController,
              physics: const BouncingScrollPhysics(),
              slivers: [
                // Custom App Bar with proper padding
                SliverAppBar(
                  expandedHeight: 120,
                  floating: false,
                  pinned: true,
                  elevation: 0,
                  backgroundColor: Colors.white,
                  leading: Container(
                    margin: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFF193475).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new, color: Color(0xFF193475), size: 18),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    titlePadding: const EdgeInsets.only(left: 70, bottom: 16), // Added left padding to separate from back button
                    title: const Text(
                      'Delivery Confirmation',
                      style: TextStyle(
                        color: Color(0xFF1E293B),
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    background: Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [
                                Colors.white,
                                const Color(0xFF193475).withOpacity(0.05),
                              ],
                            ),
                          ),
                        ),
                        Positioned( // ← Now properly inside a Stack
                          top: 40,
                          right: 20,
                          child: AnimatedBuilder(
                            animation: _shimmerAnimation,
                            builder: (context, child) {
                              return Transform.rotate(
                                angle: _shimmerAnimation.value * 0.1,
                                child: Container(
                                  width: 60,
                                  height: 60,
                                  decoration: BoxDecoration(
                                    gradient: RadialGradient(
                                      colors: [
                                        const Color(0xFF193475).withOpacity(0.2),
                                        const Color(0xFF193475).withOpacity(0.05),
                                      ],
                                    ),
                                    borderRadius: BorderRadius.circular(30),
                                  ),
                                  child: const Icon(
                                    Icons.local_shipping_outlined,
                                    color: Color(0xFF193475),
                                    size: 28,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),

                // Content
                SliverPadding(
                  padding: const EdgeInsets.all(20),
                  sliver: SliverList(
                    delegate: SliverChildListDelegate([
                      // Order Status Header with Animation (both completed and failed)
                      AnimatedBuilder(
                        animation: _pulseAnimation,
                        builder: (context, child) {
                          return Transform.scale(
                            scale: _pulseAnimation.value,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(20),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: _orderStatus == 'Failed'
                                      ? [const Color(0xFFEF4444), const Color(0xFFF87171)]
                                      : [const Color(0xFF193475), const Color(0xFF193475)],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                borderRadius: BorderRadius.circular(20),
                                boxShadow: [
                                  BoxShadow(
                                    color: (_orderStatus == 'Failed'
                                        ? const Color(0xFFEF4444)
                                        : const Color(0xFF193475)).withOpacity(0.3),
                                    blurRadius: 20,
                                    offset: const Offset(0, 8),
                                    spreadRadius: 0,
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                    child: Icon(
                                      _orderStatus == 'Failed'
                                          ? Icons.warning_rounded
                                          : Icons.assignment_turned_in_rounded,
                                      color: Colors.white,
                                      size: 32,
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'ORDER CONFIRMATION',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            letterSpacing: 1.2,
                                          ),
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          widget.orderNumber,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.2),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      _orderStatus == 'Failed' ? 'FAILED' : 'ACTIVE',
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),

                      const SizedBox(height: 24),

                      // Collapsible Order Details Card
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                              spreadRadius: 0,
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: _toggleDetails,
                              child: Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF193475).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.receipt_long,
                                      color: Color(0xFF193475),
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'Delivery Details',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                  const Spacer(),
                                  AnimatedRotation(
                                    turns: _detailsExpanded ? 0.5 : 0.0,
                                    duration: const Duration(milliseconds: 300),
                                    child: Icon(
                                      Icons.keyboard_arrow_down,
                                      color: const Color(0xFF193475),
                                      size: 24,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Collapsible content
                            SizeTransition(
                              sizeFactor: _detailsAnimation,
                              child: Column(
                                children: [
                                  const SizedBox(height: 20),
                                  _buildEnhancedDetailRow('Mechanic', widget.orderData['mechanic'] ?? 'Kim Ji Won', Icons.person),
                                  const SizedBox(height: 16),
                                  _buildEnhancedDetailRow('Bay Location', widget.orderData['bay'] ?? 'Bay 3', Icons.location_on),
                                  const SizedBox(height: 20),
                                  Container(
                                    height: 1,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          Colors.transparent,
                                          const Color(0xFF193475).withOpacity(0.2),
                                          Colors.transparent,
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 20),
                                  _buildEnhancedDetailRow('Parts to Deliver', widget.orderData['parts'] ?? 'â€¢ Brake pad x 2\nâ€¢ Oil filter x 1', Icons.build_circle),
                                  const SizedBox(height: 16),
                                  _buildEnhancedDetailRow('Delivery Address', widget.orderData['address'] ?? '4-5 Samseong-ro 14c-gil,\nGangnam District, Seoul,\nSouth Korea', Icons.place),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Status Selection
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'ORDER STATUS',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                                letterSpacing: 0.5,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(child: _buildEnhancedStatusButton('Completed', _orderStatus == 'Completed', Icons.check_circle)),
                                const SizedBox(width: 12),
                                Expanded(child: _buildEnhancedStatusButton('Failed', _orderStatus == 'Failed', Icons.cancel)),
                              ],
                            ),
                          ],
                        ),
                      ),

                      // Failure Reason Section
                      if (_orderStatus == 'Failed') ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: const Color(0xFFEF4444).withOpacity(0.2), width: 1),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFEF4444).withOpacity(0.1),
                                blurRadius: 20,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFEF4444).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: const Icon(
                                      Icons.error_outline,
                                      color: Color(0xFFEF4444),
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'Failure Reason',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Column(
                                children: [
                                  _buildEnhancedFailureReasonOption('Wrong Address', Icons.location_off),
                                  _buildEnhancedFailureReasonOption('Recipient Unavailable', Icons.person_off),
                                  _buildEnhancedFailureReasonOption('Other', Icons.more_horiz),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Smart Notes Section (reduced options)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF193475).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.note_alt,
                                    color: Color(0xFF193475),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'Smart Notes',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),

                            // Quick Templates
                            const Text(
                              'Quick Templates:',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: _noteTemplates.map((template) {
                                return GestureDetector(
                                  onTap: () => _applyNoteTemplate(template),
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: _selectedTemplate == template
                                          ? const Color(0xFF193475).withOpacity(0.1)
                                          : const Color(0xFFF8FAFC),
                                      borderRadius: BorderRadius.circular(20),
                                      border: Border.all(
                                        color: _selectedTemplate == template
                                            ? const Color(0xFF193475)
                                            : const Color(0xFFE2E8F0),
                                      ),
                                    ),
                                    child: Text(
                                      template,
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: _selectedTemplate == template
                                            ? const Color(0xFF193475)
                                            : const Color(0xFF64748B),
                                        fontWeight: _selectedTemplate == template
                                            ? FontWeight.w600
                                            : FontWeight.normal,
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),

                            const SizedBox(height: 16),

                            Container(
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: TextField(
                                controller: _notesController,
                                maxLines: 4,
                                decoration: const InputDecoration(
                                  hintText: 'Enter additional notes about the delivery...',
                                  hintStyle: TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 14,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.all(16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      // Photo Documentation Section (moved after smart notes)
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 20,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF193475).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.photo_camera,
                                    color: Color(0xFF193475),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'Photo Documentation',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 1),

                            // Photo Grid with Add Photo section
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                              ),
                              itemCount: _photos.length + 1, // +1 for add photo card
                              itemBuilder: (context, index) {
                                if (index == _photos.length) {
                                  // Add Photo Card
                                  return GestureDetector(
                                    onTap: _showPhotoCapture,
                                    child: Container(
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFF193475).withOpacity(0.3),
                                          width: 2,
                                          style: BorderStyle.solid,
                                        ),
                                      ),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Icon(
                                            Icons.photo_camera,
                                            size: 40,
                                            color: const Color(0xFF193475),
                                          ),
                                          const SizedBox(height: 8),
                                          Text(
                                            'Add Photos',
                                            style: TextStyle(
                                              color: const Color(0xFF193475),
                                              fontSize: 14,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                } else {
                                  return _buildPhotoCard(_photos[index], index);
                                }
                              },
                            ),
                          ],
                        ),
                      ),

                      // Enhanced Signature Section
                      if (_orderStatus == 'Completed' || _orderStatus == 'Failed') ...[
                        const SizedBox(height: 24),
                        Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(20),
                            border: _signatureCaptured
                                ? Border.all(color: const Color(0xFF10B981).withOpacity(0.3), width: 2)
                                : null,
                            boxShadow: [
                              BoxShadow(
                                color: _signatureCaptured
                                    ? const Color(0xFF10B981).withOpacity(0.1)
                                    : Colors.black.withOpacity(0.04),
                                blurRadius: 20,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: (_signatureCaptured
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFF193475)).withOpacity(0.1),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      _signatureCaptured ? Icons.verified : Icons.draw,
                                      color: _signatureCaptured
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFF193475),
                                      size: 20,
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  const Text(
                                    'Mechanic Signature',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: Color(0xFF1E293B),
                                    ),
                                  ),
                                  const Spacer(),
                                  if (_signatureCaptured)
                                    Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF10B981).withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'SIGNED',
                                        style: TextStyle(
                                          color: Color(0xFF10B981),
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 16),

                              if (_signatureCaptured && _signaturePreview != null)
                              // Signature Preview
                                Container(
                                  width: double.infinity,
                                  height: 120,
                                  margin: const EdgeInsets.only(bottom: 12),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFF10B981).withOpacity(0.3),
                                      width: 2,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFF10B981).withOpacity(0.1),
                                        blurRadius: 8,
                                        offset: const Offset(0, 2),
                                      ),
                                    ],
                                  ),
                                  child: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: RawImage(
                                      image: _signaturePreview,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                )
                              else
                              // Signature Capture Area
                                GestureDetector(
                                  onTap: _showSignaturePopup,
                                  child: AnimatedContainer(
                                    duration: const Duration(milliseconds: 300),
                                    width: double.infinity,
                                    height: 120,
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(0xFF193475).withOpacity(0.05),
                                          const Color(0xFF193475).withOpacity(0.02),
                                        ],
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(
                                        color: const Color(0xFF193475).withOpacity(0.3),
                                        width: 2,
                                      ),
                                    ),
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.touch_app,
                                          color: const Color(0xFF193475),
                                          size: 32,
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          'Tap to Sign',
                                          style: TextStyle(
                                            color: const Color(0xFF193475),
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),

                              if (_signatureCaptured)
                                Row(
                                  children: [
                                    TextButton.icon(
                                      onPressed: () {
                                        setState(() {
                                          _signatureCaptured = false;
                                          _signaturePreview = null;
                                          _signaturePoints.clear();
                                        });
                                      },
                                      icon: const Icon(Icons.refresh, size: 16),
                                      label: const Text('Re-sign'),
                                      style: TextButton.styleFrom(
                                        foregroundColor: const Color(0xFF193475),
                                      ),
                                    ),
                                  ],
                                ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 120), // Space for floating button
                    ]),
                  ),
                ),
              ],
            ),
          ),

          // Dialogs and Overlays
          ..._buildDialogs(),

          // Confetti Animation
          if (_deliveryConfirmed)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _confettiAnimation,
                  builder: (context, child) {
                    return CustomPaint(
                      painter: ConfettiPainter(_confettiAnimation.value),
                      size: Size.infinite,
                    );
                  },
                ),
              ),
            ),
        ],
      ),

      // Enhanced Floating Action Button - Hide when dialogs are open
      floatingActionButton: (_showSignatureDialog || _showPhotoDialog || _showCustomReasonDialogFlag || _deliveryConfirmed || _deliveryFailed)
          ? null
          : Container(
        width: MediaQuery.of(context).size.width - 40,
        height: 60,
        margin: const EdgeInsets.symmetric(horizontal: 20),
        child: FloatingActionButton.extended(
          onPressed: _isLoading ? null : _submitReport,
          backgroundColor: _orderStatus == 'Failed'
              ? const Color(0xFFEF4444)
              : const Color(0xFF193475),
          elevation: 12,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          label: _isLoading
              ? const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 12),
              Text(
                'Processing...',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          )
              : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                _orderStatus == 'Failed' ? Icons.report_problem : Icons.verified,
                color: Colors.white,
              ),
              const SizedBox(width: 8),
              Text(
                _orderStatus == 'Failed' ? 'Submit Failure Report' : 'Confirm Delivery',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
            ],
          ),
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,

      // Add bottom navigation bar same as homepage
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  Widget _buildEnhancedDetailRow(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0).withOpacity(0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF193475).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 18,
              color: const Color(0xFF193475),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.5,
                  ),
                ),
                const SizedBox(height: 8),
                // Special formatting for parts display using the same method as delivery_status.dart
                if (label == 'Parts to Deliver')
                  ..._buildPartsDisplayList(value)
                else
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 14,
                      color: Color(0xFF1E293B),
                      fontWeight: FontWeight.w500,
                      height: 1.4,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // Updated helper method to build parts display using the same sophisticated approach as delivery_status.dart
  List<Widget> _buildPartsDisplayList(String? partsString) {
    // Use _orderDetails if available (from database), otherwise fall back to widget.orderData
    final orderDetails = _orderDetails ?? widget.orderData;

    print('=== DELIVERY CONFIRMATION PARTS DISPLAY DEBUG ===');
    print('Using orderDetails keys: ${orderDetails.keys.toList()}');
    print('Order details loaded: ${_orderDetails != null}');

    // PRIORITY 1: Try to get parts from order_parts data (from Supabase) - same as delivery_status.dart
    final orderParts = orderDetails['order_parts'] ?? orderDetails['order_parts_details'];
    if (orderParts != null && orderParts is List && orderParts.isNotEmpty) {
      print('Using Supabase order_parts data: $orderParts');
      return orderParts.map<Widget>((part) {
        if (part is Map<String, dynamic>) {
          // Check for nested parts data first (from JOIN with parts table)
          final partsData = part['parts'];
          String partName;
          if (partsData is Map<String, dynamic>) {
            partName = partsData['part_name'] ?? part['part_description'] ?? 'Unknown Part';
          } else {
            partName = part['part_name'] ?? part['part_description'] ?? 'Unknown Part';
          }

          final quantity = part['quantity'] ?? 1;
          return _buildPartItem(
            partName.toString(),
            quantity > 1 ? 'x$quantity' : '',
          );
        }
        return _buildPartItem('Unknown Part', '');
      }).toList();
    }

    // PRIORITY 2: Only fall back to string format if no Supabase data - same as delivery_status.dart
    if (partsString != null && partsString.isNotEmpty) {
      print('Falling back to string format: $partsString');
      final parts = partsString.split('\n').where((part) => part.trim().isNotEmpty).toList();
      return parts.map((part) {
        final cleanPart = part.replaceFirst('• ', '').replaceFirst('â€¢ ', '').trim(); // Handle both bullet formats

        // Check if part has quantity (format: "Part Name x 2")
        final quantityMatch = RegExp(r'^(.+?) x (\d+)$').firstMatch(cleanPart);
        if (quantityMatch != null) {
          return _buildPartItem(
            quantityMatch.group(1)!.trim(),
            'x${quantityMatch.group(2)!}',
          );
        } else {
          return _buildPartItem(cleanPart, '');
        }
      }).toList();
    }

    // Fallback if no parts found anywhere - same as delivery_status.dart
    print('No parts found in either Supabase data or string format');
    return [
      _buildPartItem('No parts specified', ''),
    ];
  }

  // Build individual part item with bullet point design matching delivery_status.dart
  Widget _buildPartItem(String name, String quantity) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          // Bullet point design matching delivery_status.dart
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF193475),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              name,
              style: const TextStyle(
                color: Color(0xFF1E293B),
                fontSize: 14,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          if (quantity.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFFECFDF5),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                quantity,
                style: const TextStyle(
                  color: Color(0xFF10B981),
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildEnhancedStatusButton(String status, bool isSelected, IconData icon) {
    return GestureDetector(
      onTap: () {
        setState(() {
          _orderStatus = status;
          _signatureCaptured = false;
          _signaturePoints.clear();
          _signaturePreview = null;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: isSelected
              ? LinearGradient(
            colors: status == 'Completed'
                ? [const Color(0xFF193475), const Color(0xFF193475)]
                : [const Color(0xFFEF4444), const Color(0xFFF87171)],
          )
              : null,
          color: isSelected ? null : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isSelected
                ? Colors.transparent
                : const Color(0xFFE2E8F0),
            width: 1.5,
          ),
          boxShadow: isSelected ? [
            BoxShadow(
              color: (status == 'Completed'
                  ? const Color(0xFF193475)
                  : const Color(0xFFEF4444)).withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ] : null,
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              color: isSelected ? Colors.white : const Color(0xFF64748B),
              size: 20,
            ),
            const SizedBox(width: 8),
            Text(
              status,
              style: TextStyle(
                color: isSelected ? Colors.white : const Color(0xFF64748B),
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEnhancedFailureReasonOption(String reason, IconData icon) {
    bool isSelected = _failureReason == reason;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: () {
          setState(() {
            _failureReason = reason;
          });
          if (reason == 'Other') {
            _showCustomReasonDialog();
          }
        },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: isSelected
                ? LinearGradient(
              colors: [
                const Color(0xFFEF4444).withOpacity(0.1),
                const Color(0xFFEF4444).withOpacity(0.05),
              ],
            )
                : null,
            color: isSelected ? null : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: isSelected ? const Color(0xFFEF4444) : const Color(0xFFE2E8F0),
              width: isSelected ? 2 : 1,
            ),
          ),
          child: Row(
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 300),
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? const Color(0xFFEF4444) : const Color(0xFFCBD5E1),
                    width: 2,
                  ),
                  color: isSelected ? const Color(0xFFEF4444) : Colors.white,
                ),
                child: isSelected
                    ? const Center(
                  child: Icon(
                    Icons.circle,
                    size: 12,
                    color: Colors.white,
                  ),
                )
                    : null,
              ),
              const SizedBox(width: 16),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: isSelected
                      ? const Color(0xFFEF4444).withOpacity(0.1)
                      : const Color(0xFF64748B).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  icon,
                  color: isSelected ? const Color(0xFFEF4444) : const Color(0xFF64748B),
                  size: 18,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      reason,
                      style: TextStyle(
                        fontSize: 14,
                        color: isSelected ? const Color(0xFFEF4444) : const Color(0xFF64748B),
                        fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                    if (reason == 'Other' && _customFailureReason.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          _customFailureReason,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontStyle: FontStyle.italic,
                          ),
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

  Widget _buildPhotoCard(PhotoItem photo, int index) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              photo.file,
              width: double.infinity,
              height: double.infinity,
              fit: BoxFit.cover,
            ),
          ),
          // Overlay with category
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.only(
                  bottomLeft: Radius.circular(12),
                  bottomRight: Radius.circular(12),
                ),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withOpacity(0.7),
                  ],
                ),
              ),
              child: Text(
                photo.category,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          // Delete button
          Positioned(
            top: 8,
            right: 8,
            child: GestureDetector(
              onTap: () => _removePhoto(index),
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: const Color(0xFFEF4444),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Icon(
                  Icons.close,
                  color: Colors.white,
                  size: 16,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildDialogs() {
    List<Widget> dialogs = [];

    // Signature Dialog
    if (_showSignatureDialog) {
      dialogs.add(
        Positioned.fill(
          child: GestureDetector(
            onTap: _hideSignaturePopup,
            child: Container(
              color: Colors.black.withOpacity(0.6),
            ),
          ),
        ),
      );
      dialogs.add(
        Positioned.fill(
          child: Center(
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: const Offset(0, 0),
              ).animate(_slideAnimation),
              child: _buildEnhancedSignatureDialog(),
            ),
          ),
        ),
      );
    }

    // Photo Capture Dialog
    if (_showPhotoDialog) {
      dialogs.add(
        Positioned.fill(
          child: GestureDetector(
            onTap: _hidePhotoCapture,
            child: Container(
              color: Colors.black.withOpacity(0.6),
            ),
          ),
        ),
      );
      dialogs.add(
        Positioned.fill(
          child: Center(
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: const Offset(0, 0),
              ).animate(_slideAnimation),
              child: _buildPhotoDialog(),
            ),
          ),
        ),
      );
    }

    // Custom Reason Dialog
    if (_showCustomReasonDialogFlag) {
      dialogs.add(
        Positioned.fill(
          child: GestureDetector(
            onTap: _hideCustomReasonDialog,
            child: Container(
              color: Colors.black.withOpacity(0.6),
            ),
          ),
        ),
      );
      dialogs.add(
        Positioned.fill(
          child: Center(
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 1),
                end: const Offset(0, 0),
              ).animate(_slideAnimation),
              child: _buildCustomReasonDialog(),
            ),
          ),
        ),
      );
    }

    // Success Dialog
    if (_deliveryConfirmed) {
      dialogs.add(
        Positioned.fill(
          child: Container(
            color: Colors.black.withOpacity(0.6),
            child: Center(
              child: ScaleTransition(
                scale: _successAnimation,
                child: _buildEnhancedSuccessDialog(),
              ),
            ),
          ),
        ),
      );
    }

    // Failed Dialog
    if (_deliveryFailed) {
      dialogs.add(
        Positioned.fill(
          child: Container(
            color: Colors.black.withOpacity(0.6),
            child: Center(
              child: ScaleTransition(
                scale: _failedAnimation,
                child: _buildEnhancedFailedDialog(),
              ),
            ),
          ),
        ),
      );
    }

    return dialogs;
  }

  Widget _buildEnhancedSignatureDialog() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 30,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF193475), Color(0xFF193475)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.draw,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Mechanic Signature',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              IconButton(
                onPressed: _hideSignaturePopup,
                icon: const Icon(Icons.close, color: Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 24),

          Container(
            height: 250,
            decoration: BoxDecoration(
              border: Border.all(color: const Color(0xFF193475).withOpacity(0.3), width: 2),
              borderRadius: BorderRadius.circular(16),
              color: const Color(0xFFF8FAFC),
            ),
            child: Stack(
              children: [
                // Signature Canvas
                GestureDetector(
                  onPanStart: (details) {
                    setState(() {
                      _signaturePoints.add(details.localPosition);
                    });
                  },
                  onPanUpdate: (details) {
                    setState(() {
                      _signaturePoints.add(details.localPosition);
                    });
                  },
                  onPanEnd: (details) {
                    setState(() {
                      _signaturePoints.add(Offset.infinite);
                    });
                  },
                  child: CustomPaint(
                    painter: EnhancedSignaturePainter(_signaturePoints),
                    size: Size.infinite,
                  ),
                ),
                // Eraser Mode (Long press to activate)
                GestureDetector(
                  onLongPressStart: (details) {
                    _eraseSignature(details.localPosition, 20.0);
                  },
                  onLongPressMoveUpdate: (details) {
                    _eraseSignature(details.localPosition, 20.0);
                  },
                ),
                if (_signaturePoints.isEmpty)
                  const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.touch_app,
                          size: 48,
                          color: Color(0xFF94A3B8),
                        ),
                        SizedBox(height: 8),
                        Text(
                          'Sign here with your finger',
                          style: TextStyle(
                            color: Color(0xFF94A3B8),
                            fontSize: 16,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Long press to erase',
                          style: TextStyle(
                            color: Color(0xFFCBD5E1),
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              TextButton.icon(
                onPressed: _clearSignature,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Clear All'),
                style: TextButton.styleFrom(
                  foregroundColor: const Color(0xFF64748B),
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFF193475).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 16,
                      color: Color(0xFF193475),
                    ),
                    SizedBox(width: 4),
                    Text(
                      'Eraser Tool',
                      style: TextStyle(
                        color: Color(0xFF193475),
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF193475).withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              'I acknowledge that my electronic signature holds the same legal validity as a handwritten signature when used on documents.',
              style: TextStyle(
                fontSize: 12,
                color: Color(0xFF64748B),
                height: 1.4,
              ),
              textAlign: TextAlign.center,
            ),
          ),

          const SizedBox(height: 24),

          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: _hideSignaturePopup,
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                    foregroundColor: const Color(0xFF64748B),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _signaturePoints.isNotEmpty ? _saveSignature : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 4,
                  ),
                  child: _isLoading
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                      : const Text(
                    'Save Signature',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoDialog() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 30,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF193475), Color(0xFF193475)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.photo_camera,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Capture Photo',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              IconButton(
                onPressed: _hidePhotoCapture,
                icon: const Icon(Icons.close, color: Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // Photo Category Selection
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Photo Category:',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _currentPhotoCategories.map((category) {
                    bool isSelected = _selectedPhotoCategory == category;
                    return GestureDetector(
                      onTap: () {
                        setState(() {
                          _selectedPhotoCategory = category;
                        });
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF193475)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF193475)
                                : const Color(0xFFE2E8F0),
                          ),
                        ),
                        child: Text(
                          category,
                          style: TextStyle(
                            fontSize: 12,
                            color: isSelected ? Colors.white : const Color(0xFF64748B),
                            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Photo Guide
          AnimatedBuilder(
            animation: _photoGuideAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _photoGuideAnimation.value,
                child: Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF193475).withOpacity(0.1),
                        const Color(0xFF193475).withOpacity(0.05),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF193475).withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.camera_enhance,
                        size: 20,
                        color: Color(0xFF193475),
                      ),
                      const SizedBox(width: 8),
                      const Text(
                        'Good lighting • Keep focused • Include context',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),

          const SizedBox(height: 24),

          // Photo source options
          Row(
            children: [
              Expanded(
                child: TextButton.icon(
                  onPressed: () => _capturePhoto(source: ImageSource.gallery),
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                    foregroundColor: const Color(0xFF64748B),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.photo_library, size: 18),
                  label: const Text(
                    'Gallery',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _isCapturingPhoto ? null : () => _capturePhoto(source: ImageSource.camera),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF193475),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 4,
                  ),
                  icon: _isCapturingPhoto
                      ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                      : const Icon(Icons.camera_alt, size: 18),
                  label: Text(
                    _isCapturingPhoto ? 'Taking...' : 'Camera',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCustomReasonDialog() {
    return Container(
      margin: const EdgeInsets.all(20),
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 30,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEF4444), Color(0xFFF87171)],
                  ),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.error_outline,
                  color: Colors.white,
                  size: 24,
                ),
              ),
              const SizedBox(width: 16),
              const Expanded(
                child: Text(
                  'Specify Failure Reason',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
              ),
              IconButton(
                onPressed: _hideCustomReasonDialog,
                icon: const Icon(Icons.close, color: Color(0xFF64748B)),
              ),
            ],
          ),

          const SizedBox(height: 24),

          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: const Color(0xFFEF4444).withOpacity(0.2),
              ),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: Color(0xFFEF4444),
                  size: 20,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Text(
                    'Please provide a detailed explanation of why the delivery failed.',
                    style: TextStyle(
                      fontSize: 14,
                      color: Color(0xFF64748B),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 20),

          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: TextField(
              controller: _customReasonController,
              maxLines: 4,
              maxLength: 200,
              decoration: const InputDecoration(
                hintText: 'Enter the specific reason for delivery failure...',
                hintStyle: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 14,
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16),
                counterStyle: TextStyle(
                  color: Color(0xFF94A3B8),
                  fontSize: 12,
                ),
              ),
              style: const TextStyle(
                fontSize: 14,
                color: Color(0xFF1E293B),
              ),
              onChanged: (value) {
                setState(() {
                  _customFailureReason = value;
                });
              },
            ),
          ),

          const SizedBox(height: 24),

          Row(
            children: [
              Expanded(
                child: TextButton(
                  onPressed: () {
                    _customReasonController.clear();
                    setState(() {
                      _customFailureReason = '';
                      _failureReason = 'Wrong Address'; // Reset to default
                    });
                    _hideCustomReasonDialog();
                  },
                  style: TextButton.styleFrom(
                    backgroundColor: const Color(0xFFF1F5F9),
                    foregroundColor: const Color(0xFF64748B),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text(
                    'Cancel',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: ElevatedButton(
                  onPressed: _customFailureReason.trim().isNotEmpty
                      ? () {
                          _hideCustomReasonDialog();
                        }
                      : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFEF4444),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    elevation: 4,
                  ),
                  child: const Text(
                    'Save Reason',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEnhancedSuccessDialog() {
    return Container(
      margin: const EdgeInsets.all(40),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 30,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Success Icon
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withOpacity(0.1),
              borderRadius: BorderRadius.circular(40),
            ),
            child: const Icon(
              Icons.check_circle,
              color: Color(0xFF10B981),
              size: 50,
            ),
          ),
          
          const SizedBox(height: 24),
          
          // Success Title
          const Text(
            'Delivery Confirmed!',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          
          const SizedBox(height: 16),
          
          // Success Message
          const Text(
            'Parts have been successfully delivered to the customer.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 16,
              color: Color(0xFF64748B),
              height: 1.5,
            ),
          ),
          
          const SizedBox(height: 32),
          
          // Done Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF10B981),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Done',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEnhancedFailedDialog() {
    return Container(
      margin: const EdgeInsets.all(40),
      padding: const EdgeInsets.all(32),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 30,
            offset: const Offset(0, 20),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Failed Icon
          Container(
            width: 80,
            height: 80,
            decoration: BoxDecoration(
              color: const Color(0xFFEF4444).withOpacity(0.1),
              borderRadius: BorderRadius.circular(40),
            ),
            child: const Icon(
              Icons.cancel,
              color: Color(0xFFEF4444),
              size: 50,
            ),
          ),

          const SizedBox(height: 24),

          // Failed Title
          const Text(
            'Delivery Failed',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),

          const SizedBox(height: 16),

          // Failed Message
          Text(
            'Delivery could not be completed.\nReason: ${_failureReason == 'Other' ? _customFailureReason : _failureReason}',
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              color: Color(0xFF64748B),
              height: 1.5,
            ),
          ),

          const SizedBox(height: 32),

          // Done Button
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false,
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFEF4444),
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: const Text(
                'Done',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBottomNavigationBar() {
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
          if (index != _currentIndex) {
            setState(() {
              _currentIndex = index;
            });
            // Handle navigation using direct MaterialPageRoute
            switch (index) {
              case 0:
                // Navigate to home page
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const HomePage()),
                  (route) => false,
                );
                break;
              case 1:
                // Navigate to profile page
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => ProfilePage(mechanicData: _currentMechanic),
                  ),
                );
                break;
            }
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
}
