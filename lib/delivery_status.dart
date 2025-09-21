import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'supabase_config.dart';
import 'delivery_confirmation_page.dart';
import 'delivery_proof_view.dart';
import 'home_page.dart';
import 'profile_page.dart';
import 'dart:convert';

class DeliveryStatusPage extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const DeliveryStatusPage({
    super.key,
    required this.orderData,
  });

  @override
  State<DeliveryStatusPage> createState() => _DeliveryStatusPageState();
}

class _DeliveryStatusPageState extends State<DeliveryStatusPage>
    with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;
  bool _isLoading = false;
  Map<String, dynamic>? _orderDetails;
  List<Map<String, dynamic>> _partsChecklist = [];
  String _currentStatus = 'pending';

  // Bottom navigation bar state
  int _currentIndex = 0;
  Map<String, dynamic>? _currentMechanic;

  @override
  void initState() {
    super.initState();

    // Initialize status from the passed order data immediately
    _currentStatus = widget.orderData['status'] ?? 'pending';

    _pulseController = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 0.95, end: 1.05).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _loadOrderDetails();
    _loadCurrentMechanic();
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _loadOrderDetails() async {
    try {
      final orderNumber = widget.orderData['order_number'];
      final details = await DeliveryService.getOrderDetails(orderNumber);

      print('=== DELIVERY STATUS DEBUG ===');
      print('Order details keys: ${details?.keys.toList()}');
      print('parts_to_deliver: ${details?['parts_to_deliver']}');
      print('order_parts: ${details?['order_parts']}');
      print('order_parts_details: ${details?['order_parts_details']}');

      if (details != null && mounted) {
        setState(() {
          _orderDetails = details;
          _currentStatus = details['status'] ?? 'pending';
          // Update to handle both old and new data structure
          final partsData = details['parts_to_deliver'] ??
                           _generatePartsStringFromOrderParts(details['order_parts']) ??
                           _generatePartsStringFromOrderParts(details['order_parts_details']);
          print('Final partsData: $partsData');
          _parsePartsChecklist(partsData);
        });
      }
    } catch (e) {
      print('Error loading order details: $e');
    }
  }

  // New method to generate parts string from order_parts JSON data
  String? _generatePartsStringFromOrderParts(dynamic orderParts) {
    if (orderParts == null) return null;

    print('_generatePartsStringFromOrderParts called with: $orderParts (type: ${orderParts.runtimeType})');

    try {
      List<dynamic> partsList = [];

      if (orderParts is String) {
        // If it's a JSON string, try to parse it
        try {
          final decoded = json.decode(orderParts);
          if (decoded is List) {
            partsList = decoded;
          }
        } catch (e) {
          print('Failed to parse JSON string: $e');
          return null;
        }
      } else if (orderParts is List) {
        partsList = orderParts;
      } else {
        print('orderParts is neither String nor List: ${orderParts.runtimeType}');
        return null;
      }

      print('Parsed partsList: $partsList');
      if (partsList.isEmpty) return null;

      final result = partsList.map((part) {
        if (part is Map<String, dynamic>) {
          // Check for parts data nested within the order_parts structure
          final partsData = part['parts'];
          if (partsData is Map<String, dynamic>) {
            final partName = partsData['part_name'] ?? part['part_description'] ?? 'Unknown Part';
            final quantity = part['quantity'] ?? 1;
            return quantity > 1 ? '• $partName x $quantity' : '• $partName';
          } else {
            final partName = part['part_name'] ?? part['part_description'] ?? 'Unknown Part';
            final quantity = part['quantity'] ?? 1;
            return quantity > 1 ? '• $partName x $quantity' : '• $partName';
          }
        }
        return '• Unknown Part';
      }).join('\n');

      print('Generated parts string: $result');
      return result;
    } catch (e) {
      print('Error generating parts string from order_parts: $e');
      return null;
    }
  }

  void _parsePartsChecklist(String? partsString) {
    if (partsString == null || partsString.isEmpty) return;

    final parts = partsString.split('\n').where((part) => part.trim().isNotEmpty).toList();
    _partsChecklist = parts.map((part) => <String, dynamic>{
      'name': part.replaceFirst('• ', '').trim(),
      'checked': false,
    }).toList();
  }

  // Enhanced method to parse and format parts for display
  List<Map<String, dynamic>> _parsePartsForDisplay(String? partsString) {
    if (partsString == null || partsString.isEmpty) {
      return [{'name': 'No parts specified', 'quantity': ''}];
    }

    final parts = partsString.split('\n').where((part) => part.trim().isNotEmpty).toList();
    return parts.map((part) {
      final cleanPart = part.replaceFirst('• ', '').trim();

      // Check if part has quantity (format: "Part Name x 2")
      final quantityMatch = RegExp(r'^(.+?) x (\d+)$').firstMatch(cleanPart);
      if (quantityMatch != null) {
        return {
          'name': quantityMatch.group(1)!.trim(),
          'quantity': 'x${quantityMatch.group(2)!}',
        };
      } else {
        return {
          'name': cleanPart,
          'quantity': '',
        };
      }
    }).toList();
  }

  // Add phone call function
  Future<void> _makePhoneCall() async {
    final orderDetails = _orderDetails ?? widget.orderData;
    final phoneNumber = orderDetails['recipient_phone']?.toString();

    // Debug: Print all available keys and the phone number value
    print('Available keys in orderDetails: ${orderDetails.keys.toList()}');
    print('recipient_phone value: $phoneNumber');
    print('_orderDetails keys: ${_orderDetails?.keys.toList()}');
    print('widget.orderData keys: ${widget.orderData.keys.toList()}');

    if (phoneNumber == null || phoneNumber.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Phone number not available. Available keys: ${orderDetails.keys.toList()}'),
          backgroundColor: const Color(0xFFEF4444),
          duration: const Duration(seconds: 5),
        ),
      );
      return;
    }

    // Clean phone number (remove spaces, dashes, etc.)
    final cleanedPhone = phoneNumber.replaceAll(RegExp(r'[^\d+]'), '');
    final Uri phoneUri = Uri(scheme: 'tel', path: cleanedPhone);

    try {
      // Try launching with explicit external application mode
      await launchUrl(
        phoneUri,
        mode: LaunchMode.externalApplication,
      );
    } catch (e) {
      print('Launch error: $e');
      // Fallback: try with platform default mode
      try {
        await launchUrl(phoneUri);
      } catch (fallbackError) {
        print('Fallback launch error: $fallbackError');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Cannot make phone calls: $e'),
              backgroundColor: const Color(0xFFEF4444),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error making phone call: ${e.toString()}'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    }
  }

  Future<void> _updateOrderStatus(String newStatus) async {
    setState(() {
      _isLoading = true;
    });

    try {
      final orderNumber = widget.orderData['order_number'];

      if (newStatus == 'picked_up') {
        // Show parts checklist confirmation
        final confirmed = await _showPartsChecklistDialog();
        if (!confirmed) {
          setState(() {
            _isLoading = false;
          });
          return;
        }
      }

      final success = await DeliveryService.updateDeliveryStatus(
        orderNumber: orderNumber,
        newStatus: newStatus,
      );

      if (success && mounted) {
        // Reload order details to get updated timestamps
        await _loadOrderDetails();

        if (newStatus == 'picked_up') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Status updated to Picked Up!'),
              backgroundColor: Color(0xFF193475),
            ),
          );
        } else if (newStatus == 'en_route') {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Status updated to En Route!'),
              backgroundColor: Color(0xFF193475),
            ),
          );
        }
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to update status. Please try again.'),
              backgroundColor: Color(0xFFEF4444),
            ),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error: ${e.toString()}'),
            backgroundColor: const Color(0xFFEF4444),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  Future<bool> _showPartsChecklistDialog() async {
    return await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: const Text(
            'Ensure that you have picked up:',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1E293B),
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: _partsChecklist.map((part) => CheckboxListTile(
              value: part['checked'] as bool,
              onChanged: (bool? value) {
                setDialogState(() {
                  part['checked'] = value ?? false;
                });
              },
              title: Text(
                part['name'] as String,
                style: const TextStyle(
                  fontSize: 14,
                  color: Color(0xFF1E293B),
                ),
              ),
              controlAffinity: ListTileControlAffinity.leading,
              activeColor: const Color(0xFF193475),
            )).toList(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: _partsChecklist.every((part) => part['checked'] as bool == true)
                  ? () => Navigator.of(context).pop(true)
                  : null,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF193475),
                foregroundColor: Colors.white,
              ),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ),
    ) ?? false;
  }

  Future<void> _markAsDelivered() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DeliveryConfirmationPage(
          orderData: {
            'mechanic': _orderDetails?['mechanic_name'] ?? widget.orderData['mechanic_name'],
            'bay': _orderDetails?['workshop_bay'] ?? widget.orderData['workshop_bay'],
            'address': _orderDetails?['delivery_address'] ?? widget.orderData['delivery_address'],
            'parts': _orderDetails?['parts_to_deliver'] ?? widget.orderData['parts_to_deliver'],
          },
          orderNumber: widget.orderData['order_number'],
        ),
      ),
    );

    if (result == true && mounted) {
      // Reload order details to get updated status
      await _loadOrderDetails();
      Navigator.pop(context, true); // Return to home page
    }
  }

  String _formatDeliveryDate(String? dateString) {
    if (dateString == null) return 'Not set';

    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year} ${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return 'Invalid date';
    }
  }

  // New method to format delivery date without time
  String _formatDeliveryDateOnly(String? dateString) {
    if (dateString == null) return 'Not set';

    try {
      final date = DateTime.parse(dateString);
      return '${date.day}/${date.month}/${date.year}';
    } catch (e) {
      return 'Invalid date';
    }
  }

  String _formatPartsToDeliver(String? parts) {
    if (parts == null || parts.isEmpty) return 'No parts specified';
    return parts;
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

  Widget _getNextActionButton() {
    // Hide all action buttons for completed deliveries
    if (['delivered', 'failed'].contains(_currentStatus)) {
      return const SizedBox.shrink();
    }

    switch (_currentStatus) {
      case 'pending':
        return _buildActionButton(
          'Mark as Picked Up',
              () => _updateOrderStatus('picked_up'),
          const Color(0xFF193475),
        );
      case 'picked_up':
        return _buildActionButton(
          'Mark as En Route',
              () => _updateOrderStatus('en_route'),
          const Color(0xFF193475),
        );
      case 'en_route':
        return _buildActionButton(
          'Mark as Delivered',
          _markAsDelivered,
          const Color(0xFF193475),
        );
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _buildActionButton(String text, VoidCallback? onPressed, Color color) {
    return Container(
      width: MediaQuery.of(context).size.width - 40,
      height: 60,
      margin: const EdgeInsets.symmetric(horizontal: 20),
      child: FloatingActionButton.extended(
        onPressed: _isLoading ? null : onPressed,
        backgroundColor: color,
        elevation: 8,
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
              'Updating...',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        )
            : Text(
          text,
          style: const TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final orderDetails = _orderDetails ?? widget.orderData;
    final isCompleted = ['delivered', 'failed'].contains(_currentStatus);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: Container(
          margin: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF193475).withOpacity(0.1),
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
          'Delivery Status',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Order ID Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: _currentStatus == 'delivered'
                      ? [const Color(0xFF10B981), const Color(0xFF34D399)]
                      : _currentStatus == 'failed'
                      ? [const Color(0xFFEF4444), const Color(0xFFF87171)]
                      : [const Color(0xFF193475), const Color(0xFF193475)],
                ),
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: (_currentStatus == 'delivered'
                        ? const Color(0xFF193475)
                        : _currentStatus == 'failed'
                        ? const Color(0xFFEF4444)
                        : const Color(0xFF193475)).withOpacity(0.3),
                    blurRadius: 20,
                    offset: const Offset(0, 8),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      _currentStatus == 'delivered'
                          ? Icons.verified_rounded
                          : _currentStatus == 'failed'
                          ? Icons.warning_rounded
                          : Icons.receipt_long,
                      color: Colors.white,
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _currentStatus == 'delivered'
                              ? 'DELIVERY COMPLETED'
                              : _currentStatus == 'failed'
                              ? 'DELIVERY FAILED'
                              : 'ORDER ID',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          orderDetails['order_number']?.toString() ?? 'Unknown Order',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        // Show both estimated and actual dates
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Use delivery_date as the estimated delivery date (without time)
                            if (orderDetails['delivery_date'] != null)
                              Text(
                                'Est: ${_formatDeliveryDateOnly(orderDetails['delivery_date']?.toString())}',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 11,
                                ),
                              ),
                            Text(
                              isCompleted
                                  ? _formatDeliveryDate(orderDetails[_currentStatus == 'delivered' ? 'delivered_at' : 'failed_at']?.toString())
                                  : 'Scheduled delivery',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 12,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  // Updated phone icon with tap functionality
                  GestureDetector(
                    onTap: _makePhoneCall,
                    child: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Icon(
                        isCompleted ? Icons.check_circle : Icons.phone,
                        color: Colors.white,
                        size: 20,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Parts to Deliver Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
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
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(
                          Icons.inventory_2_outlined,
                          color: Color(0xFF193475),
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 12),
                      const Text(
                        'Parts to Deliver',
                        style: TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  ..._buildPartsDisplayList(orderDetails['parts_to_deliver']?.toString()),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Order Details Card
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  _buildDetailRow(
                    'Mechanic',
                    orderDetails['mechanic_name']?.toString() ?? 'Unknown Mechanic',
                  ),
                  const SizedBox(height: 20),
                  _buildDetailRow(
                    'Bay',
                    orderDetails['workshop_bay']?.toString() ?? 'Unknown Bay',
                  ),
                  const SizedBox(height: 20),
                  // Add recipient phone row
                  _buildDetailRow(
                    'Recipient',
                    orderDetails['recipient_phone']?.toString() ?? 'Phone not available',
                  ),
                  const SizedBox(height: 20),
                  _buildDetailRow(
                    'Address',
                    orderDetails['delivery_address']?.toString() ?? 'Address not specified',
                  ),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Status Timeline
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                children: [
                  // Order Created
                  _buildTimelineItem(
                    icon: Icons.assignment,
                    title: 'Order Created',
                    date: _formatDeliveryDate(orderDetails['created_at']?.toString()),
                    isCompleted: true,
                    isActive: false,
                  ),

                  _buildTimelineConnector(isCompleted: true),

                  // Picked Up
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      final isActive = _currentStatus == 'pending';
                      final isCompleted = ['picked_up', 'en_route', 'delivered', 'failed'].contains(_currentStatus);

                      return Transform.scale(
                        scale: isActive ? _pulseAnimation.value : 1.0,
                        child: _buildTimelineItem(
                          icon: Icons.check_circle_outline,
                          title: 'Picked Up',
                          date: isCompleted ? _formatDeliveryDate(orderDetails['picked_up_at']?.toString()) : null,
                          isCompleted: isCompleted,
                          isActive: isActive,
                        ),
                        );
                    },
                  ),

                  _buildTimelineConnector(isCompleted: ['en_route', 'delivered', 'failed'].contains(_currentStatus)),

                  // En Route
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      final isActive = _currentStatus == 'picked_up';
                      final isCompleted = ['en_route', 'delivered', 'failed'].contains(_currentStatus);

                      return Transform.scale(
                        scale: isActive ? _pulseAnimation.value : 1.0,
                        child: _buildTimelineItem(
                          icon: Icons.local_shipping,
                          title: 'En Route',
                          date: isCompleted ? _formatDeliveryDate(orderDetails['en_route_at']?.toString()) : null,
                          isCompleted: isCompleted,
                          isActive: isActive,
                        ),
                      );
                    },
                  ),

                  _buildTimelineConnector(isCompleted: ['delivered', 'failed'].contains(_currentStatus)),

                  // Delivered/Failed (Final Status)
                  AnimatedBuilder(
                    animation: _pulseAnimation,
                    builder: (context, child) {
                      final isActive = _currentStatus == 'en_route';
                      final isDelivered = _currentStatus == 'delivered';
                      final isFailed = _currentStatus == 'failed';
                      final isCompleted = isDelivered || isFailed;

                      return Transform.scale(
                        scale: isActive ? _pulseAnimation.value : 1.0,
                        child: _buildTimelineItem(
                          icon: isFailed ? Icons.cancel : Icons.verified,
                          title: isFailed ? 'Delivery Failed' : 'Delivered',
                          date: isCompleted
                              ? _formatDeliveryDate(orderDetails[isFailed ? 'failed_at' : 'delivered_at']?.toString())
                              : null,
                          isCompleted: isCompleted,
                          isActive: isActive,
                          isLast: true,
                          isFailed: isFailed,
                        ),
                        );
                    },
                  ),
                ],
              ),
            ),

            const SizedBox(height: 100), // Space for floating button

            // Failed to deliver link widget - show for pending, picked_up, and en_route orders
            if (['pending', 'picked_up', 'en_route'].contains(_currentStatus))
              Container(
                padding: const EdgeInsets.only(bottom: 100), // Space for bottom nav
                child: TextButton(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DeliveryConfirmationPage(
                          orderData: {
                            'mechanic': orderDetails['mechanic_name'] ?? 'Unknown Mechanic',
                            'bay': orderDetails['workshop_bay'] ?? 'Unknown Bay',
                            'address': orderDetails['delivery_address'] ?? 'Address not specified',
                            'parts': orderDetails['parts_to_deliver'] ?? 'No parts specified',
                          },
                          orderNumber: orderDetails['order_number']?.toString() ?? '',
                        ),
                      ),
                    ).then((result) {
                      if (result == true && mounted) {
                        _loadOrderDetails(); // Reload to get updated status
                      }
                    });
                  },
                  child: const Text(
                    'Failed to deliver? tap here',
                    style: TextStyle(
                      color: Color(0xFFEF4444),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),

      // Action Button - Only show if not completed
      floatingActionButton: _getNextActionButton(),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,

      // Bottom navigation bar - Always show
      bottomNavigationBar: _buildBottomNavigationBar(),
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


  Widget _buildDetailRow(String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 14,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              color: Color(0xFF1E293B),
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTimelineConnector({required bool isCompleted}) {
    return Container(
      width: 2,
      height: 30,
      margin: const EdgeInsets.only(left: 19),
      color: isCompleted
          ? const Color(0xFF193475)
          : const Color(0xFFE2E8F0),
    );
  }

  Widget _buildTimelineItem({
    required IconData icon,
    required String title,
    String? date,
    required bool isCompleted,
    required bool isActive,
    bool isLast = false,
    bool isFailed = false,
  }) {
    Color itemColor = isFailed
        ? const Color(0xFFEF4444)
        : isCompleted
        ? const Color(0xFF193475)
        : isActive
        ? const Color(0xFF193475)
        : const Color(0xFF94A3B8);

    return Row(
      children: [
        Container(
          width: 40,
          height: 40,
          decoration: BoxDecoration(
            color: isCompleted
                ? itemColor
                : isActive
                ? itemColor.withOpacity(0.1)
                : const Color(0xFFF1F5F9),
            shape: BoxShape.circle,
            border: isActive && !isCompleted
                ? Border.all(color: itemColor, width: 2)
                : null,
          ),
          child: Icon(
            isCompleted ? (isFailed ? Icons.close : Icons.check) : icon,
            color: isCompleted
                ? Colors.white
                : isActive
                ? itemColor
                : const Color(0xFF94A3B8),
            size: 20,
          ),
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: isCompleted || isActive
                      ? const Color(0xFF1E293B)
                      : const Color(0xFF94A3B8),
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (date != null)
                Text(
                  date,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
              // Add "View Proof" button for delivered/failed orders
              if (isCompleted && isLast && ['delivered', 'failed'].contains(_currentStatus))
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: TextButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => DeliveryProofViewPage(
                            orderNumber: widget.orderData['order_number'],
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.visibility, size: 16),
                    label: const Text('View Delivery Proof'),
                    style: TextButton.styleFrom(
                      foregroundColor: itemColor,
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 30),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  List<Widget> _buildPartsDisplayList(String? partsString) {
    final orderDetails = _orderDetails ?? widget.orderData;

    // PRIORITY 1: Try to get parts from order_parts data (from Supabase)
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

    // PRIORITY 2: Only fall back to string format if no Supabase data
    if (partsString != null && partsString.isNotEmpty) {
      print('Falling back to string format: $partsString');
      final parts = partsString.split('\n').where((part) => part.trim().isNotEmpty).toList();
      return parts.map((part) {
        final cleanPart = part.replaceFirst('• ', '').trim();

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

    // Fallback if no parts found anywhere
    print('No parts found in either Supabase data or string format');
    return [
      _buildPartItem('No parts specified', ''),
    ];
  }

  Widget _buildPartItem(String name, String quantity) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          // Changed from checkbox to bullet point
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
}
