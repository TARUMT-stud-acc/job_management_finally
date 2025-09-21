import 'package:flutter/material.dart';
import 'dart:ui' as ui;
import 'supabase_config.dart';
import 'dart:convert';
import 'custom_painters.dart';

class DeliveryProofViewPage extends StatefulWidget {
  final String orderNumber;

  const DeliveryProofViewPage({
    super.key,
    required this.orderNumber,
  });

  @override
  State<DeliveryProofViewPage> createState() => _DeliveryProofViewPageState();
}

class _DeliveryProofViewPageState extends State<DeliveryProofViewPage>
    with TickerProviderStateMixin {

  late AnimationController _slideController;
  late AnimationController _detailsController;
  late Animation<double> _slideAnimation;
  late Animation<double> _detailsAnimation;

  List<Offset> _signaturePoints = [];
  ui.Image? _signaturePreview;
  bool _showPhotoDialog = false;
  Map<String, dynamic>? _selectedPhoto;
  bool _detailsExpanded = false;
  bool _isLoading = true;
  Map<String, dynamic>? _proofData;
  List<Map<String, dynamic>> _photos = [];

  @override
  void initState() {
    super.initState();

    _slideController = AnimationController(
      duration: const Duration(milliseconds: 400),
      vsync: this,
    );

    _detailsController = AnimationController(
      duration: const Duration(milliseconds: 300),
      vsync: this,
    );

    _slideAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _slideController, curve: Curves.easeOutCubic),
    );

    _detailsAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _detailsController, curve: Curves.easeInOut),
    );

    _loadProofData();
  }

  @override
  void dispose() {
    _slideController.dispose();
    _detailsController.dispose();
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

  Future<void> _loadProofData() async {
    try {
      final data = await DeliveryService.getDeliveryProof(widget.orderNumber);

      print('=== DELIVERY PROOF DEBUG ===');
      print('Raw data received: $data');
      print('Data is null: ${data == null}');

      if (data == null) {
        setState(() {
          _isLoading = false;
        });
        _showSnackBar('No delivery proof found for order ${widget.orderNumber}', isError: true);
        return;
      }

      // Also load detailed order information to get proper parts data
      final orderDetails = await DeliveryService.getOrderDetails(widget.orderNumber);

      setState(() {
        _proofData = data;
        // Merge order details with proof data for better parts information
        if (orderDetails != null && _proofData != null) {
          _proofData!['order_parts'] = orderDetails['order_parts'];
          _proofData!['order_parts_details'] = orderDetails['order_parts_details'];
        }
        // Safely extract photos data with null check
        _photos = (data['photos_data'] != null && data['photos_data'] is List)
            ? List<Map<String, dynamic>>.from(data['photos_data'])
            : [];
        _isLoading = false;
      });

      print('Proof data keys: ${data.keys.toList()}');
      print('Order details loaded: ${orderDetails != null}');
      print('Photos count: ${_photos.length}');
      print('Photos data: ${data['photos_data']}');
      print('Order parts: ${orderDetails?['order_parts']}');

      // Parse and recreate signature if available
      if (data['signature_points'] != null) {
        await _parseSignatureData(data['signature_points']);
      }
    } catch (e) {
      print('Error in _loadProofData: $e');
      setState(() {
        _isLoading = false;
      });
      _showSnackBar('Error loading delivery proof: $e', isError: true);
    }
  }

  Future<void> _parseSignatureData(dynamic signatureData) async {
    try {
      Map<String, dynamic> signatureJson;

      if (signatureData is String) {
        signatureJson = json.decode(signatureData);
      } else if (signatureData is Map<String, dynamic>) {
        signatureJson = signatureData;
      } else {
        return;
      }

      // Extract points from the JSON structure
      List<dynamic> pointsJson = signatureJson['points'] ?? [];

      List<Offset> points = [];
      for (var point in pointsJson) {
        if (point is Map<String, dynamic>) {
          if (point['isInfinite'] == true) {
            points.add(Offset.infinite);
          } else {
            double x = (point['x'] as num).toDouble();
            double y = (point['y'] as num).toDouble();
            points.add(Offset(x, y));
          }
        }
      }

      setState(() {
        _signaturePoints = points;
      });

      // Generate signature preview from points
      await _generateSignaturePreview();
    } catch (e) {
      print('Error parsing signature data: $e');
    }
  }

  Future<void> _generateSignaturePreview() async {
    if (_signaturePoints.isEmpty) return;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = const Size(300, 150);

    // White background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()
        ..color = Colors.white,
    );

    // Draw signature using the same method as in confirmation page
    Paint paint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    Path path = Path();
    for (int i = 0; i < _signaturePoints.length; i++) {
      if (_signaturePoints[i] != Offset.infinite) {
        // Scale points to fit preview size (same scaling as confirmation page)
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

  void _showPhotoEnlarged(Map<String, dynamic> photo) {
    setState(() {
      _selectedPhoto = photo;
      _showPhotoDialog = true;
    });
    _slideController.forward();
  }

  void _hidePhotoDialog() {
    _slideController.reverse().then((_) {
      setState(() {
        _showPhotoDialog = false;
        _selectedPhoto = null;
      });
    });
  }

  void _showSnackBar(String message, {bool isError = false}) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: isError ? const Color(0xFFEF4444) : const Color(
              0xFF10B981),
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12)),
        ),
      );
    }
  }

  String _formatDateTime(String? dateTimeString) {
    if (dateTimeString == null) return 'Not available';

    try {
      final dateTime = DateTime.parse(dateTimeString);
      return '${dateTime.day}/${dateTime.month}/${dateTime.year} ${dateTime.hour
          .toString().padLeft(2, '0')}:${dateTime.minute.toString().padLeft(
          2, '0')}';
    } catch (e) {
      return 'Invalid date';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF3B4CB8).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(
                  Icons.arrow_back_ios_new, color: Color(0xFF3B4CB8), size: 18),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          title: const Text(
            'Delivery Proof',
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B4CB8)),
          ),
        ),
      );
    }

    if (_proofData == null) {
      return Scaffold(
        backgroundColor: const Color(0xFFF8FAFC),
        appBar: AppBar(
          backgroundColor: Colors.white,
          elevation: 0,
          leading: Container(
            margin: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: const Color(0xFF3B4CB8).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: IconButton(
              icon: const Icon(
                  Icons.arrow_back_ios_new, color: Color(0xFF3B4CB8), size: 18),
              onPressed: () => Navigator.pop(context),
            ),
          ),
          title: const Text(
            'Delivery Proof',
            style: TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 20,
              fontWeight: FontWeight.bold,
            ),
          ),
          centerTitle: true,
        ),
        body: const Center(
          child: Text(
            'No delivery proof found',
            style: TextStyle(
              fontSize: 18,
              color: Color(0xFF64748B),
            ),
          ),
        ),
      );
    }

    final status = _proofData!['status'] as String;
    final isCompleted = status == 'delivered';
    final isFailed = status == 'failed';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: Stack(
        children: [
          CustomScrollView(
            physics: const BouncingScrollPhysics(),
            slivers: [
              // Custom App Bar
              SliverAppBar(
                expandedHeight: 120,
                floating: false,
                pinned: true,
                elevation: 0,
                backgroundColor: Colors.white,
                leading: Container(
                  margin: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF3B4CB8).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: IconButton(
                    icon: const Icon(
                        Icons.arrow_back_ios_new, color: Color(0xFF3B4CB8),
                        size: 18),
                    onPressed: () => Navigator.pop(context),
                  ),
                ),
                flexibleSpace: FlexibleSpaceBar(
                  titlePadding: const EdgeInsets.only(left: 70, bottom: 16),
                  title: const Text(
                    'Delivery Proof',
                    style: TextStyle(
                      color: Color(0xFF1E293B),
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  background: Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          Colors.white,
                          const Color(0xFF3B4CB8).withOpacity(0.05),
                        ],
                      ),
                    ),
                  ),
                ),
              ),

              // Content
              SliverPadding(
                padding: const EdgeInsets.all(20),
                sliver: SliverList(
                  delegate: SliverChildListDelegate([
                    // Order Status Header
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isCompleted
                              ? [const Color(0xFF10B981), const Color(0xFF34D399)]
                              : [const Color(0xFFEF4444), const Color(0xFFF87171)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: [
                          BoxShadow(
                            color: (isCompleted
                                ? const Color(0xFF10B981)
                                : const Color(0xFFEF4444)).withOpacity(0.3),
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
                              isCompleted
                                  ? Icons.verified_rounded
                                  : Icons.warning_rounded,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  isCompleted
                                      ? 'DELIVERY COMPLETED'
                                      : 'DELIVERY FAILED',
                                  style: const TextStyle(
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
                                const SizedBox(height: 4),
                                Text(
                                  _formatDateTime(_proofData![isCompleted
                                      ? 'delivered_at'
                                      : 'failed_at']),
                                  style: TextStyle(
                                    color: Colors.white.withOpacity(0.8),
                                    fontSize: 12,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              isCompleted ? 'SUCCESS' : 'FAILED',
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

                    const SizedBox(height: 24),

                    // Order Details Card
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
                                    color: const Color(0xFF3B4CB8).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.receipt_long,
                                    color: Color(0xFF3B4CB8),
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
                                  child: const Icon(
                                    Icons.keyboard_arrow_down,
                                    color: Color(0xFF3B4CB8),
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
                                _buildDetailRow('Mechanic',
                                    _proofData!['mechanic_name'] ?? 'Unknown',
                                    Icons.person),
                                const SizedBox(height: 16),
                                _buildDetailRow('Bay Location',
                                    _proofData!['workshop_bay'] ?? 'Unknown',
                                    Icons.location_on),
                                const SizedBox(height: 20),
                                Container(
                                  height: 1,
                                  decoration: BoxDecoration(
                                    gradient: LinearGradient(
                                      colors: [
                                        Colors.transparent,
                                        const Color(0xFF3B4CB8).withOpacity(0.2),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 20),
                                _buildDetailRow('Parts Delivered',
                                    _proofData!['parts_to_deliver'] ??
                                        'Not specified', Icons.build_circle),
                                const SizedBox(height: 16),
                                _buildDetailRow('Delivery Address',
                                    _proofData!['delivery_address'] ??
                                        'Not specified', Icons.place),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Failure Reason Section (only for failed deliveries)
                    if (isFailed) ...[
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(color: const Color(0xFFEF4444)
                              .withOpacity(0.2), width: 1),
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
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEF4444).withOpacity(0.05),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(
                                  color: const Color(0xFFEF4444).withOpacity(0.2),
                                ),
                              ),
                              child: Text(
                                _proofData!['failure_reason'] ??
                                    'No reason specified',
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF1E293B),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Notes Section (if any)
                    if (_proofData!['delivery_notes'] != null &&
                        _proofData!['delivery_notes']
                            .toString()
                            .isNotEmpty) ...[
                      const SizedBox(height: 24),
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
                                    color: const Color(0xFF3B4CB8).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.note_alt,
                                    color: Color(0xFF3B4CB8),
                                    size: 20,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                const Text(
                                  'Delivery Notes',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1E293B),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Container(
                              width: double.infinity,
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF8FAFC),
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: const Color(0xFFE2E8F0)),
                              ),
                              child: Text(
                                _proofData!['delivery_notes'],
                                style: const TextStyle(
                                  fontSize: 14,
                                  color: Color(0xFF1E293B),
                                  height: 1.4,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Photos Section (if any)
                    if (_photos.isNotEmpty) ...[
                      const SizedBox(height: 24),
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
                                    color: const Color(0xFF3B4CB8).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: const Icon(
                                    Icons.photo_camera,
                                    color: Color(0xFF3B4CB8),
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
                            const SizedBox(height: 16),

                            // Photo Grid
                            GridView.builder(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 12,
                                mainAxisSpacing: 12,
                                childAspectRatio: 1.0,
                              ),
                              itemCount: _photos.length,
                              itemBuilder: (context, index) {
                                final photo = _photos[index];
                                return _buildPhotoCard(photo);
                              },
                            ),
                          ],
                        ),
                      ),
                    ],

                    // Signature Section
                    if (_proofData!['signature_points'] != null ||
                        (_proofData!['signature_data'] != null &&
                            _proofData!['signature_data'].toString().isNotEmpty)) ...[
                      const SizedBox(height: 24),
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color: isCompleted
                                  ? const Color(0xFF10B981).withOpacity(0.3)
                                  : const Color(0xFFEF4444).withOpacity(0.3),
                              width: 2
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: isCompleted
                                  ? const Color(0xFF10B981).withOpacity(0.1)
                                  : const Color(0xFFEF4444).withOpacity(0.1),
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
                                    color: isCompleted
                                        ? const Color(0xFF10B981).withOpacity(0.1)
                                        : const Color(0xFFEF4444).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    Icons.verified,
                                    color: isCompleted
                                        ? const Color(0xFF10B981)
                                        : const Color(0xFFEF4444),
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
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: isCompleted
                                        ? const Color(0xFF10B981).withOpacity(0.1)
                                        : const Color(0xFFEF4444).withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    'VERIFIED',
                                    style: TextStyle(
                                      color: isCompleted
                                          ? const Color(0xFF10B981)
                                          : const Color(0xFFEF4444),
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            if (_signaturePreview != null)
                              Container(
                                width: double.infinity,
                                height: 120,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isCompleted
                                        ? const Color(0xFF10B981).withOpacity(0.3)
                                        : const Color(0xFFEF4444).withOpacity(0.3),
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isCompleted
                                          ? const Color(0xFF10B981).withOpacity(0.1)
                                          : const Color(0xFFEF4444).withOpacity(0.1),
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
                              Container(
                                width: double.infinity,
                                height: 120,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border: Border.all(
                                    color: isCompleted
                                        ? const Color(0xFF10B981).withOpacity(0.3)
                                        : const Color(0xFFEF4444).withOpacity(0.3),
                                    width: 2,
                                  ),
                                  boxShadow: [
                                    BoxShadow(
                                      color: isCompleted
                                          ? const Color(0xFF10B981).withOpacity(0.1)
                                          : const Color(0xFFEF4444).withOpacity(0.1),
                                      blurRadius: 8,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.draw,
                                        size: 32,
                                        color: isCompleted
                                            ? const Color(0xFF10B981)
                                            : const Color(0xFFEF4444),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        'Digital Signature Captured',
                                        style: TextStyle(
                                          color: isCompleted
                                              ? const Color(0xFF10B981)
                                              : const Color(0xFFEF4444),
                                          fontSize: 14,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            const SizedBox(height: 12),
                            Text(
                              'Signed at: ${_formatDateTime(_proofData![isCompleted
                                  ? 'delivered_at'
                                  : 'failed_at'])}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],

                    const SizedBox(height: 40),
                  ]),
                ),
              ),
            ],
          ),

          // Photo Zoom Dialog
          if (_showPhotoDialog && _selectedPhoto != null) ...[
            GestureDetector(
              onTap: _hidePhotoDialog,
              child: Container(
                color: Colors.black.withOpacity(0.8),
                width: double.infinity,
                height: double.infinity,
              ),
            ),
            Center(
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: const Offset(0, 1),
                  end: const Offset(0, 0),
                ).animate(_slideAnimation),
                child: Container(
                  margin: const EdgeInsets.all(20),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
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
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF3B4CB8), Color(0xFF6366F1)],
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.photo,
                              color: Colors.white,
                              size: 20,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Text(
                              'Photo Detail',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: _hidePhotoDialog,
                            icon: const Icon(Icons.close, color: Color(0xFF64748B)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),

                      // Enlarged photo container
                      Container(
                        width: double.infinity,
                        height: 300,
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: InteractiveViewer(
                            panEnabled: true,
                            boundaryMargin: const EdgeInsets.all(20),
                            minScale: 1.0,
                            maxScale: 3.0,
                            child: Image.network(
                              _selectedPhoto!['photo_url'] ?? '',
                              fit: BoxFit.contain,
                              width: double.infinity,
                              height: double.infinity,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  width: double.infinity,
                                  height: double.infinity,
                                  color: const Color(0xFFF8FAFC),
                                  child: const Center(
                                    child: Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(
                                          Icons.broken_image,
                                          size: 64,
                                          color: Color(0xFF94A3B8),
                                        ),
                                        SizedBox(height: 16),
                                        Text(
                                          'Image could not be loaded',
                                          style: TextStyle(
                                            color: Color(0xFF94A3B8),
                                            fontSize: 16,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                              loadingBuilder: (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Container(
                                  width: double.infinity,
                                  height: double.infinity,
                                  color: const Color(0xFFF8FAFC),
                                  child: const Center(
                                    child: CircularProgressIndicator(
                                      valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B4CB8)),
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Photo info
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Category: ${_selectedPhoto!['photo_category'] ?? 'Unknown'}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF1E293B),
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Captured: ${_formatDateTime(_selectedPhoto!['photo_timestamp'])}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              'Pinch to zoom • Drag to pan',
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
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDetailRow(String label, String value, IconData icon) {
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
              color: const Color(0xFF3B4CB8).withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              icon,
              size: 18,
              color: const Color(0xFF3B4CB8),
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
                // Special formatting for parts display
                if (label == 'Parts Delivered')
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
    // Use _proofData if available (from database), otherwise fall back to string format
    final orderDetails = _proofData ?? {};

    print('=== DELIVERY PROOF PARTS DISPLAY DEBUG ===');
    print('Using proofData keys: ${orderDetails.keys.toList()}');
    print('Parts string: $partsString');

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
    if (partsString != null && partsString.isNotEmpty && partsString != 'Not specified') {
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
      padding: const EdgeInsets.only(bottom: 12), // Increased padding to match delivery_status.dart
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

  Widget _buildPhotoCard(Map<String, dynamic> photo) {
    return GestureDetector(
      onTap: () => _showPhotoEnlarged(photo),
      child: Container(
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
            // Photo display
            Container(
              width: double.infinity,
              height: double.infinity,
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Stack(
                  children: [
                    // Real photo image
                    Image.network(
                      photo['photo_url'] ?? '',
                      fit: BoxFit.cover,
                      width: double.infinity,
                      height: double.infinity,
                      errorBuilder: (context, error, stackTrace) {
                        return const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.broken_image,
                                size: 32,
                                color: Color(0xFF94A3B8),
                              ),
                              SizedBox(height: 8),
                              Text(
                                'Image Error',
                                style: TextStyle(
                                  color: Color(0xFF94A3B8),
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                      loadingBuilder: (context, child, loadingProgress) {
                        if (loadingProgress == null) return child;
                        return const Center(
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF3B4CB8)),
                          ),
                        );
                      },
                    ),
                    // Zoom icon overlay
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(
                          Icons.zoom_in,
                          color: Colors.white,
                          size: 16,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            // Category overlay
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
                  photo['photo_category'] ?? 'Photo',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

