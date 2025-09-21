import 'package:flutter/material.dart';
import 'supabase_config.dart';
import 'part_detail_view.dart';
import 'delivery_status.dart';
import 'profile_page.dart';

class PartRequestDetailsPage extends StatefulWidget {
  final Map<String, dynamic> orderData;

  const PartRequestDetailsPage({
    super.key,
    required this.orderData,
  });

  @override
  State<PartRequestDetailsPage> createState() => _PartRequestDetailsPageState();
}

class _PartRequestDetailsPageState extends State<PartRequestDetailsPage> {
  Map<String, dynamic>? _orderDetails;
  List<Map<String, dynamic>> _partsList = [];
  bool _isLoading = true;
  Map<int, bool> _checkedItems = {}; // Track checkbox states
  int _currentIndex = 0; // For bottom navigation

  @override
  void initState() {
    super.initState();
    _loadOrderDetails();
  }

  Future<void> _loadOrderDetails() async {
    try {
      final orderNumber = widget.orderData['order_number'];
      final details = await DeliveryService.getOrderDetails(orderNumber);

      if (details != null) {
        setState(() {
          _orderDetails = details;
          _parsePartsList(details['parts_to_deliver']);
          _isLoading = false;
        });
      }
    } catch (e) {
      print('Error loading order details: $e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  void _parsePartsList(String? partsString) {
    print('=== _parsePartsList called ===');
    print('Order details keys: ${_orderDetails?.keys.toList()}');

    // Clear any existing parts list to prevent duplication
    _partsList.clear();

    // First check if we have the new structured data from parts table
    if (_orderDetails != null && _orderDetails!['order_parts'] != null) {
      print('=== Using order_parts from database (correct path) ===');
      _parsePartsFromDatabase(_orderDetails!['order_parts']);
      return; // Early return to prevent fallback execution
    }

    // Also check for 'order_part' (alternative naming) - only if order_parts doesn't exist
    if (_orderDetails != null && _orderDetails!['order_part'] != null) {
      print('=== Using order_part from database (alternative path) ===');
      _parsePartsFromDatabase(_orderDetails!['order_part']);
      return; // Early return to prevent fallback execution
    }

    print('=== FALLBACK: No database parts found, using string parsing ===');

    // Enhanced fallback parsing with realistic SKU generation - only if no database parts found
    if (partsString != null && partsString.isNotEmpty) {
      final parts = partsString.split('\n').where((part) => part.trim().isNotEmpty).toList();
      _partsList = parts.asMap().entries.map((entry) {
        final index = entry.key;
        final part = entry.value;
        final cleanPart = part.replaceFirst('• ', '').trim();
        final match = RegExp(r'^(.+?) x (\d+)$').firstMatch(cleanPart);

        // Initialize checkbox state
        _checkedItems[index] = false;

        if (match != null) {
          return {
            'id': index,
            'brand': _generateBrand(match.group(1)!.trim()),
            'name': match.group(1)!.trim(),
            'quantity': int.parse(match.group(2)!),
            'sku': _generateRealisticSKU(match.group(1)!.trim()),
            'image': _getPartIcon(match.group(1)!.trim()),
            'description': _generateDescription(match.group(1)!.trim()),
            'car_type': 'Honda',
            'manufacturer': _generateManufacturer(match.group(1)!.trim()),
            'country_of_manufacture': _generateCountry(match.group(1)!.trim()),
          };
        } else {
          return {
            'id': index,
            'brand': _generateBrand(cleanPart),
            'name': cleanPart,
            'quantity': 1,
            'sku': _generateRealisticSKU(cleanPart),
            'image': _getPartIcon(cleanPart),
            'description': _generateDescription(cleanPart),
            'car_type': 'Honda',
            'manufacturer': _generateManufacturer(cleanPart),
            'country_of_manufacture': _generateCountry(cleanPart),
          };
        }
      }).cast<Map<String, dynamic>>().toList();
    } else {
      print('=== No parts data available from any source ===');
      _partsList = []; // Ensure empty list if no data
    }
  }

  void _parsePartsFromDatabase(List<dynamic> orderParts) {
    print('=== PARSING PARTS FROM DATABASE ===');
    print('Order parts data: $orderParts');

    _partsList = orderParts.asMap().entries.map((entry) {
      final index = entry.key;
      final orderPart = entry.value;
      final part = orderPart['parts'];

      print('Processing orderPart $index: $orderPart');
      print('Parts data: $part');

      // Initialize checkbox state
      _checkedItems[index] = false;

      if (part != null) {
        print('Part ID from database: ${part['id']} (type: ${part['id'].runtimeType})');
        // Use real data from parts table - part_name now comes from the joined parts table
        return {
          'id': index,
          'part_id': part['id'], // This should be UUID from parts table
          'brand': part['brand'] ?? 'Unknown Brand',
          'name': part['part_name'] ?? 'Unknown Part', // Get name from parts table via JOIN
          'quantity': orderPart['quantity'] ?? 1,
          'sku': part['sku_number'] ?? 'Unknown SKU',
          'image': _getIconFromName(part['icon_name']),
          'description': part['description'] ?? 'No description available',
          'car_type': part['car_type'] ?? 'Universal',
          'manufacturer': part['manufacturer'] ?? 'Unknown Manufacturer',
          'country_of_manufacture': part['country_of_manufacture'] ?? 'Unknown',
          'category': part['category'] ?? 'general',
        };
      } else {
        // Fallback when parts JOIN fails - use part_description or generate name
        final partName = orderPart['part_description'] ?? 'Unknown Part';
        print('No parts join data, using fallback for: $partName');
        return {
          'id': index,
          'part_id': orderPart['part_id'], // Use part_id from order_part if available
          'brand': _generateBrand(partName),
          'name': partName,
          'quantity': orderPart['quantity'] ?? 1,
          'sku': _generateRealisticSKU(partName),
          'image': _getPartIcon(partName),
          'description': orderPart['part_description'] ?? _generateDescription(partName),
          'car_type': 'Honda',
          'manufacturer': _generateManufacturer(partName),
          'country_of_manufacture': _generateCountry(partName),
        };
      }
    }).cast<Map<String, dynamic>>().toList();

    print('Final parts list: $_partsList');
  }

  IconData _getIconFromName(String? iconName) {
    if (iconName == null) return Icons.settings;

    switch (iconName) {
      case 'disc_full':
        return Icons.disc_full;
      case 'filter_alt':
        return Icons.filter_alt;
      case 'settings_input_component':
        return Icons.settings_input_component;
      case 'oil_barrel':
        return Icons.oil_barrel;
      case 'thermostat':
        return Icons.thermostat;
      default:
        return Icons.settings;
    }
  }

  // Remove unused methods and fix deprecated warnings
  void _toggleCheckbox(int index, bool? value) {
    // Don't allow checkbox changes if status is delivered or failed
    if (_isStatusFinal()) {
      return;
    }
    setState(() {
      _checkedItems[index] = value ?? false;
    });
  }

  // Helper method to check if status is final (delivered or failed)
  bool _isStatusFinal() {
    final orderDetails = _orderDetails ?? widget.orderData;
    final status = orderDetails['status']?.toString() ?? '';
    return status == 'delivered' || status == 'failed';
  }

  int get _totalQuantity {
    return _partsList.fold<int>(0, (sum, part) => sum + (part['quantity'] as int));
  }

  void _updateStatus() {
    // If status is final, navigate to view status instead of updating
    if (_isStatusFinal()) {
      _navigateToDeliveryStatus();
      return;
    }

    // Check if all items are checked
    bool allItemsChecked = _partsList.isNotEmpty &&
        _partsList.every((part) {
          int index = _partsList.indexOf(part);
          return _checkedItems[index] == true;
        });

    if (!allItemsChecked) {
      // Show confirmation dialog if not all items are checked
      _showUpdateConfirmationDialog();
    } else {
      // Navigate directly if all items are checked
      _navigateToDeliveryStatus();
    }
  }

  void _showUpdateConfirmationDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.orange[600],
                size: 28,
              ),
              const SizedBox(width: 12),
              const Text(
                'Confirm Update',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Not all items have been checked off yet. Are you sure you want to proceed with updating the delivery status?',
                style: TextStyle(
                  fontSize: 16,
                  color: Color(0xFF64748B),
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.orange[50],
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.orange[200]!),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.orange[600],
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_getCheckedItemsCount()} of ${_partsList.length} items checked',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.orange[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              ),
              child: const Text(
                'Cancel',
                style: TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.of(context).pop();
                _navigateToDeliveryStatus();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF193475),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                'Proceed',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  int _getCheckedItemsCount() {
    return _checkedItems.values.where((checked) => checked == true).length;
  }

  void _navigateToDeliveryStatus() async {
    // Import delivery_status.dart at the top of the file if not already imported
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => DeliveryStatusPage(
          orderData: widget.orderData,
        ),
      ),
    );

    // Refresh the page if the delivery status was updated
    if (result == true || result != null) {
      _loadOrderDetails();
    }
  }

  String _formatDeliveryDate(String? dateString) {
    if (dateString == null) return 'Date not set';

    try {
      final date = DateTime.parse(dateString);
      final months = [
        'JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN',
        'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'
      ];

      return '${date.day} ${months[date.month - 1]} ${date.year}';
    } catch (e) {
      return 'Invalid date';
    }
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'delivered':
        return const Color(0xFF10B981);
      case 'failed':
        return const Color(0xFFEF4444);
      case 'en_route':
        return const Color(0xFFF59E0B);
      case 'picked_up':
        return const Color(0xFF8B5CF6);
      default:
        return const Color(0xFF94A3B8);
    }
  }

  String _getStatusText(String status) {
    switch (status) {
      case 'delivered':
        return 'Delivered';
      case 'failed':
        return 'Failed';
      case 'en_route':
        return 'En Route';
      case 'picked_up':
        return 'Picked Up';
      default:
        return 'Pending';
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderDetails = _orderDetails ?? widget.orderData;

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
          'Part Request Details',
          style: TextStyle(
            color: Color(0xFF1E293B),
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
        ),
      )
          : Column(
        children: [
          // Order Header Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(20),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: const Color(0xFF193475),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF193475).withValues(alpha: 0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'ORDER ID',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          orderDetails['order_number']?.toString() ?? '0000000',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: _getStatusColor(orderDetails['status'] ?? 'picked_up'),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        _getStatusText(orderDetails['status'] ?? 'picked_up'),
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 13),
              ],
            ),
          ),

          // Parts List Header
          Container(
            width: double.infinity,
            margin: const EdgeInsets.symmetric(horizontal: 20),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFF193475),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF193475).withValues(alpha: 0.2),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  child: const Text(
                    'ITEMS',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Text(
                    'DESCRIPTION',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                ),
                const Text(
                  'QUANTITY',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Parts List
          Expanded(
            child: Container(
              margin: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.04),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: _partsList.isEmpty
                  ? const Center(
                child: Text(
                  'No parts specified',
                  style: TextStyle(
                    color: Color(0xFF94A3B8),
                    fontSize: 16,
                  ),
                ),
              )
                  : ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: _partsList.length,
                separatorBuilder: (context, index) => const Divider(
                  color: Color(0xFFE2E8F0),
                  height: 32,
                ),
                itemBuilder: (context, index) {
                  final part = _partsList[index];
                  return _buildNewPartItem(part, index);
                },
              ),
            ),
          ),

          // Bottom Section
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
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Total\nQuantity',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF1E293B),
                          height: 1.2,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF193475).withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          '$_totalQuantity',
                          style: const TextStyle(
                            fontSize: 32,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF193475),
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 140,
                        height: 48,
                        child: ElevatedButton(
                          onPressed: _updateStatus,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF193475),
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          child: Text(
                            _isStatusFinal() ? 'View Status' : 'Update Status',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: _buildBottomNavBar(),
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
          // Handle navigation
          if (index == 0) {
            // Navigate to home - pop back to previous screen
            Navigator.pop(context);
          } else if (index == 1) {
            // Navigate to profile page using direct navigation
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

  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: const Color(0xFF64748B).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(
            icon,
            size: 20,
            color: const Color(0xFF64748B),
          ),
        ),
        const SizedBox(width: 16),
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
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 16,
                  color: Color(0xFF1E293B),
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPartItem(String partName, int quantity) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF10B981), Color(0xFF34D399)],
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.settings,
              color: Colors.white,
              size: 24,
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  partName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Quantity: $quantity',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF10B981).withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'x$quantity',
              style: const TextStyle(
                color: Color(0xFF10B981),
                fontSize: 14,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNewPartItem(Map<String, dynamic> part, int index) {
    // Safe data extraction with null checks and proper defaults
    final partName = part['name']?.toString() ?? 'Unknown Part';
    final quantity = part['quantity'] is int ? part['quantity'] as int :
    int.tryParse(part['quantity']?.toString() ?? '1') ?? 1;
    final brand = part['brand']?.toString() ?? 'Unknown Brand';
    final sku = part['sku']?.toString() ?? 'Unknown SKU';
    final isChecked = _checkedItems[index] ?? false;

    return Container(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          // Part Image - now uses Supabase URL or fallback to asset
          _buildPartImage(part),
          const SizedBox(width: 16),
          // Part Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  brand,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  partName,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1E293B),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  sku,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(height: 4),
                GestureDetector(
                  onTap: () async {
                    try {
                      await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => PartDetailView(
                            partData: part,
                            initialCheckboxState: isChecked,
                            isStatusFinal: _isStatusFinal(),
                            onCheckboxChanged: (bool newValue) {
                              setState(() {
                                _checkedItems[index] = newValue;
                              });
                            },
                          ),
                        ),
                      );
                    } catch (e) {
                      print('Error navigating to PartDetailView: $e');
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('Error opening part details: ${e.toString()}'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF3B82F6).withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text(
                      'View details',
                      style: TextStyle(
                        fontSize: 11,
                        color: Color(0xFF3B82F6),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Quantity
          Container(
            margin: const EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              '$quantity',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: Color(0xFF1E293B),
              ),
            ),
          ),
          // Checkbox - only show if delivery status is not final
          if (!_isStatusFinal())
            Transform.scale(
              scale: 1.2,
              child: Checkbox(
                value: isChecked,
                onChanged: (value) => _toggleCheckbox(index, value),
                activeColor: const Color(0xFF10B981),
                checkColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ),
        ],
      ),
    );
  }

  // Build part image widget with database image fetching capability
  Widget _buildPartImage(Map<String, dynamic> part) {
    final imageUrl = _getPartImageUrl(part);
    final partName = part['name']?.toString() ?? 'Unknown Part';
    final partId = part['part_id']?.toString();

    print('_buildPartImage called with URL: $imageUrl for part: $partName');

    // If we need to fetch from database, use the DatabaseImageWidget
    if (imageUrl.startsWith('FETCH_FROM_DATABASE:')) {
      final actualPartId = imageUrl.split(':')[1];
      return _DatabaseImageWidget(
        partId: actualPartId,
        partName: partName,
        width: 60,
        height: 60,
        showPrimaryOnly: true, // Show only primary image in list view
      );
    }

    // Otherwise use the regular image widget
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: imageUrl.isNotEmpty
            ? Image.network(
          imageUrl,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) {
              print('Image loaded successfully: $imageUrl');
              return child;
            }
            return Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                      : null,
                  strokeWidth: 2,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            print('ERROR loading image $imageUrl: $error');
            return Icon(
              _getPartIcon(partName),
              color: const Color(0xFF64748B),
              size: 24,
            );
          },
        )
            : Icon(
          _getPartIcon(partName),
          color: const Color(0xFF64748B),
          size: 24,
        ),
      ),
    );
  }

  // Helper method to get image URL based on part name
  String _getPartImageUrl(Map<String, dynamic> part) {
    final partName = part['name']?.toString() ?? 'Unknown Part';
    final partId = part['part_id']?.toString() ?? part['id']?.toString(); // Check both part_id and id fields

    print('=== _getPartImageUrl DEBUG ===');
    print('Part name: $partName');
    print('Part ID (part_id): ${part['part_id']}');
    print('Part ID (id): ${part['id']}');
    print('Final Part ID: $partId');
    print('Raw part data: $part');

    // First check if part has image_path from database
    final imagePath = part['image_path'];
    if (imagePath != null && imagePath.toString().isNotEmpty) {
      print('DEBUG: Found image_path in database: $imagePath');

      // Check if the database contains the old incorrect filename and fix it
      String correctedPath = imagePath.toString();
      if (correctedPath.contains('BremborakePad1.webp')) {
        correctedPath = 'BremboBrakePad1.webp';
        print('DEBUG: Corrected incorrect filename from database: $correctedPath');
      }

      if (correctedPath.startsWith('http')) {
        print('DEBUG: Using full URL from image_path: $correctedPath');
        return correctedPath;
      } else {
        // Use Supabase client to get proper URL
        final correctedUrl = SupabaseConfig.client.storage
            .from('parts')
            .getPublicUrl(correctedPath);
        print('DEBUG: Generated URL from database path: $correctedUrl');
        return correctedUrl;
      }
    }

    // If no image_path, try to get primary image from part_images table
    if (partId != null && partId.isNotEmpty) {
      print('DEBUG: No image_path found, attempting to fetch from part_images table for part_id: $partId');
      // This will be handled asynchronously by _buildPartImage widget
      return 'FETCH_FROM_DATABASE:$partId';
    }

    // Final fallback: return empty string to show icon
    print('DEBUG: No image source found for part: $partName, using icon fallback');
    return '';
  }

  // Helper method to get image URL based on part name
  String _getPartImageFromName(String partName) {
    final cleanName = partName.toLowerCase().trim();

    print('Checking part name: "$cleanName"');

    // Comprehensive mapping of part names to your actual image files in the parts bucket

    // Brake-related parts
    if (cleanName.contains('brake') ||
        cleanName.contains('pad') ||
        cleanName.contains('brembo') ||
        cleanName.contains('disc')) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('BremboBrakePad1.webp');
      print('Matched brake part, returning: $imageUrl');
      return imageUrl;
    }

    // Filter-related parts
    if (cleanName.contains('filter') ||
        cleanName.contains('air filter') ||
        cleanName.contains('oil filter') ||
        cleanName.contains('fuel filter') ||
        cleanName.contains('cabin filter')) {
      // You can add specific filter images here when available
      // For now, we'll use a placeholder approach
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('filter_placeholder.webp');
      print('Matched filter part, returning: $imageUrl');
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
      print('Matched suspension part, returning: $imageUrl');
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
      print('Matched oil/fluid part, returning: $imageUrl');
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
      print('Matched coolant part, returning: $imageUrl');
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
      print('Matched ignition part, returning: $imageUrl');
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
      print('Matched belt/timing part, returning: $imageUrl');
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
      print('Matched exhaust part, returning: $imageUrl');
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
      print('Matched electrical part, returning: $imageUrl');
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
      print('Matched tire/wheel part, returning: $imageUrl');
      return imageUrl;
    }

    // Default fallback - use the brake pad image as a generic automotive part image
    if (cleanName.isNotEmpty) {
      final imageUrl = SupabaseConfig.client.storage
          .from('parts')
          .getPublicUrl('BremboBrakePad1.webp');
      print('Using fallback brake pad image for: $cleanName, URL: $imageUrl');
      return imageUrl;
    }

    print('No image found for: $cleanName');
    return '';
  }

  // Generate image icon fallback for parts without images
  IconData _getPartIcon(String partName) {
    // Return appropriate icon based on part type
    if (partName.toLowerCase().contains('brake')) return Icons.disc_full;
    if (partName.toLowerCase().contains('filter')) return Icons.filter_alt;
    if (partName.toLowerCase().contains('spring')) return Icons.settings_input_component;
    if (partName.toLowerCase().contains('oil')) return Icons.oil_barrel;
    if (partName.toLowerCase().contains('coolant')) return Icons.thermostat;
    return Icons.precision_manufacturing;
  }

  // Keep existing fallback methods for backward compatibility
  String _generateBrand(String partName) {
    // Generate brand based on part type
    if (partName.toLowerCase().contains('brake')) return 'Brembo';
    if (partName.toLowerCase().contains('filter')) return 'Mahle';
    if (partName.toLowerCase().contains('spring')) return 'Eibach';
    if (partName.toLowerCase().contains('oil')) return 'Ryco';
    if (partName.toLowerCase().contains('coolant')) return 'ALBRO';
    return 'Brand';
  }


  String _generateDescription(String partName) {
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
    return 'Quality automotive part designed for optimal performance and reliability.';
  }

  String _generateManufacturer(String partName) {
    if (partName.toLowerCase().contains('brake')) return 'Brembo S.p.A';
    if (partName.toLowerCase().contains('filter')) return 'Mahle Anand Filter Systems Limited';
    if (partName.toLowerCase().contains('spring')) return 'Eibach Springs';
    if (partName.toLowerCase().contains('oil')) return 'Ryco Filters';
    if (partName.toLowerCase().contains('coolant')) return 'ALBRO Automotive';
    return 'OEM Manufacturer';
  }

  String _generateCountry(String partName) {
    if (partName.toLowerCase().contains('brake')) return 'Italy';
    if (partName.toLowerCase().contains('filter')) return 'Malaysia';
    if (partName.toLowerCase().contains('spring')) return 'Germany';
    if (partName.toLowerCase().contains('oil')) return 'Australia';
    if (partName.toLowerCase().contains('coolant')) return 'Malaysia';
    return 'Various';
  }

  // Generate realistic SKU numbers based on part names
  String _generateRealisticSKU(String partName) {
    final cleanName = partName.toLowerCase().trim();

    if (cleanName.contains('brake pad')) return 'BRK-PAD-001';
    if (cleanName.contains('brake disc')) return 'BRK-DISC-001';
    if (cleanName.contains('air filter')) return 'FLT-AIR-001';
    if (cleanName.contains('oil filter')) return 'FLT-OIL-001';
    if (cleanName.contains('fuel filter')) return 'FLT-FUEL-001';
    if (cleanName.contains('spark plug')) return 'SPK-NGK-001';
    if (cleanName.contains('timing belt')) return 'ENG-BELT-001';
    if (cleanName.contains('water pump')) return 'ENG-PUMP-001';
    if (cleanName.contains('coolant')) return 'COOL-001';
    if (cleanName.contains('transmission fluid')) return 'TRANS-ATF-001';

    // Generate a generic SKU for unknown parts
    final words = cleanName.split(' ');
    final prefix = words.length > 1
        ? '${words[0].substring(0, 3).toUpperCase()}-${words[1].substring(0, 3).toUpperCase()}'
        : words[0].substring(0, 6).toUpperCase();
    return '$prefix-001';
  }
}

// Database Image Widget for fetching images from part_images table
class _DatabaseImageWidget extends StatefulWidget {
  final String partId;
  final String partName;
  final double width;
  final double height;
  final bool showPrimaryOnly;

  const _DatabaseImageWidget({
    required this.partId,
    required this.partName,
    required this.width,
    required this.height,
    this.showPrimaryOnly = false,
  });

  @override
  State<_DatabaseImageWidget> createState() => _DatabaseImageWidgetState();
}

class _DatabaseImageWidgetState extends State<_DatabaseImageWidget> {
  String? _imageUrl;
  bool _isLoading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _loadImage();
  }

  Future<void> _loadImage() async {
    try {
      print('DatabaseImageWidget: Loading image for part ID: ${widget.partId}');
      final imageUrl = await PartImageService.getPrimaryImageUrl(widget.partId);

      if (mounted) {
        setState(() {
          _imageUrl = imageUrl;
          _isLoading = false;
          _hasError = imageUrl == null;
        });
      }

      if (imageUrl != null) {
        print('DatabaseImageWidget: Successfully loaded primary image URL: $imageUrl');
      } else {
        print('DatabaseImageWidget: No primary image found for part ID: ${widget.partId}');
      }
    } catch (e) {
      print('DatabaseImageWidget: Error loading primary image for part ${widget.partId}: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _hasError = true;
        });
      }
    }
  }

  IconData _getPartIcon(String partName) {
    if (partName.toLowerCase().contains('brake')) return Icons.disc_full;
    if (partName.toLowerCase().contains('filter')) return Icons.filter_alt;
    if (partName.toLowerCase().contains('spring')) return Icons.settings_input_component;
    if (partName.toLowerCase().contains('oil')) return Icons.oil_barrel;
    if (partName.toLowerCase().contains('coolant')) return Icons.thermostat;
    return Icons.precision_manufacturing;
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: widget.width,
      height: widget.height,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
          width: 1,
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(11),
        child: _isLoading
            ? Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
            ),
          ),
        )
            : _hasError || _imageUrl == null
            ? Icon(
          _getPartIcon(widget.partName),
          color: const Color(0xFF64748B),
          size: 24,
        )
            : Image.network(
          _imageUrl!,
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return Center(
              child: SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                  value: loadingProgress.expectedTotalBytes != null
                      ? loadingProgress.cumulativeBytesLoaded /
                      loadingProgress.expectedTotalBytes!
                      : null,
                  strokeWidth: 2,
                  valueColor: const AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
                ),
              ),
            );
          },
          errorBuilder: (context, error, stackTrace) {
            print('Network image error for ${widget.partId}: $error');
            return Icon(
              _getPartIcon(widget.partName),
              color: const Color(0xFF64748B),
              size: 24,
            );
          },
        ),
      ),
    );
  }
}

