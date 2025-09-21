import 'package:flutter/material.dart';
import 'supabase_config.dart';
import 'profile_page.dart';
import 'delivery_status.dart';
import 'part_details.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _currentIndex = 0;
  Map<String, dynamic>? _currentMechanic;
  List<Map<String, dynamic>> _deliveryOrders = [];
  List<Map<String, dynamic>> _filteredOrders = [];
  Map<String, int> _deliveryStats = {};
  bool _isLoading = true;
  final TextEditingController _searchController = TextEditingController();
  DateTime? _selectedDate;
  String? _statusFilter;
  bool _isDefaultPendingView = true; // Track if we're showing default pending view

  @override
  void initState() {
    super.initState();
    _loadCurrentMechanic();
    _searchController.addListener(_filterOrders);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _filterOrders() {
    final query = _searchController.text.toLowerCase();
    setState(() {
      _applyFilters(query: query);
    });
  }

  void _applyFilters({String? query, DateTime? date, String? status}) {
    setState(() {
      var filteredList = _deliveryOrders.where((order) {
        // Text filter
        if (query != null && query.isNotEmpty) {
          final orderNumber = order['order_number']?.toString().toLowerCase() ?? '';
          final statusText = _getStatusText(order['status'] ?? '').toLowerCase();

          // Check if query matches either order number or status text
          if (!orderNumber.contains(query) && !statusText.contains(query)) {
            return false;
          }
        }

        // Date filter
        if (date != null) {
          if (order['delivery_date'] == null) return false;
          final orderDate = DateTime.parse(order['delivery_date']);
          if (orderDate.year != date.year ||
              orderDate.month != date.month ||
              orderDate.day != date.day) return false;
        }

        // Status filter
        if (status != null && status.isNotEmpty) {
          if (order['status'] != status) return false;
        }

        return true;
      }).toList();

      // Apply the same sorting logic to filtered results
      filteredList.sort((a, b) {
        try {
          final dateA = a['delivery_date']?.toString();
          final timeA = a['delivery_time']?.toString();
          final dateB = b['delivery_date']?.toString();
          final timeB = b['delivery_time']?.toString();

          if (dateA == null && dateB == null) return 0;
          if (dateA == null) return 1;
          if (dateB == null) return -1;

          final parsedDateA = DateTime.parse(dateA);
          final parsedDateB = DateTime.parse(dateB);

          if (parsedDateA.year == parsedDateB.year &&
              parsedDateA.month == parsedDateB.month &&
              parsedDateA.day == parsedDateB.day) {

            if (timeA == null && timeB == null) return 0;
            if (timeA == null) return 1;
            if (timeB == null) return -1;

            final timePartsA = timeA.split(':');
            final timePartsB = timeB.split(':');

            if (timePartsA.length >= 2 && timePartsB.length >= 2) {
              final hourA = int.tryParse(timePartsA[0]) ?? 0;
              final minuteA = int.tryParse(timePartsA[1]) ?? 0;
              final hourB = int.tryParse(timePartsB[0]) ?? 0;
              final minuteB = int.tryParse(timePartsB[1]) ?? 0;

              final totalMinutesA = hourA * 60 + minuteA;
              final totalMinutesB = hourB * 60 + minuteB;

              return totalMinutesA.compareTo(totalMinutesB);
            }
          }

          return parsedDateA.compareTo(parsedDateB);

        } catch (e) {
          return 0;
        }
      });

      _filteredOrders = filteredList;
    });
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate ?? DateTime.now(),
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );

    if (picked != null && picked != _selectedDate) {
      setState(() {
        _selectedDate = picked;
        _applyFilters(date: picked, status: _statusFilter);
      });
    }
  }

  void _clearAllFilters() {
    setState(() {
      _searchController.clear();
      _selectedDate = null;
      _statusFilter = null;
      _isDefaultPendingView = true; // Return to default pending view
      // Filter back to pending orders only
      _filteredOrders = _deliveryOrders.where((order) =>
      order['status'] == null ||
          order['status'] == '' ||
          order['status'] == 'pending'
      ).toList();
    });
  }

  void _filterByStatus(String? status) {
    setState(() {
      _statusFilter = status;
      _applyFilters(status: status);
    });
  }

  Future<void> _loadCurrentMechanic() async {
    final mechanic = await AuthService.getCurrentMechanic();
    if (mechanic != null) {
      setState(() {
        _currentMechanic = mechanic;
      });
      _loadDeliveryData();
    }
  }

  Future<void> _loadDeliveryData() async {
    if (_currentMechanic == null) return;

    setState(() {
      _isLoading = true;
    });

    final mechanicId = _currentMechanic!['mechanic_data']['id'];

    final orders = await DeliveryService.getMyDeliveryOrders(mechanicId: mechanicId);
    final stats = await DeliveryService.getMyDeliveryStats(mechanicId: mechanicId);

    // Sort orders by delivery date and time (nearest to latest)
    orders.sort((a, b) {
      try {
        // Get delivery date and time for order a
        final dateA = a['delivery_date']?.toString();
        final timeA = a['delivery_time']?.toString();

        // Get delivery date and time for order b
        final dateB = b['delivery_date']?.toString();
        final timeB = b['delivery_time']?.toString();

        // Handle null dates - put them at the end
        if (dateA == null && dateB == null) return 0;
        if (dateA == null) return 1;
        if (dateB == null) return -1;

        // Parse dates
        final parsedDateA = DateTime.parse(dateA);
        final parsedDateB = DateTime.parse(dateB);

        // If dates are the same, compare by time
        if (parsedDateA.year == parsedDateB.year &&
            parsedDateA.month == parsedDateB.month &&
            parsedDateA.day == parsedDateB.day) {

          // Handle null times - put them at the end of the same day
          if (timeA == null && timeB == null) return 0;
          if (timeA == null) return 1;
          if (timeB == null) return -1;

          // Parse times (assuming format like "22:30:00" or "22:30")
          final timePartsA = timeA.split(':');
          final timePartsB = timeB.split(':');

          if (timePartsA.length >= 2 && timePartsB.length >= 2) {
            final hourA = int.tryParse(timePartsA[0]) ?? 0;
            final minuteA = int.tryParse(timePartsA[1]) ?? 0;
            final hourB = int.tryParse(timePartsB[0]) ?? 0;
            final minuteB = int.tryParse(timePartsB[1]) ?? 0;

            final totalMinutesA = hourA * 60 + minuteA;
            final totalMinutesB = hourB * 60 + minuteB;

            return totalMinutesA.compareTo(totalMinutesB);
          }
        }

        // Compare by date
        return parsedDateA.compareTo(parsedDateB);

      } catch (e) {
        // If there's any parsing error, maintain original order
        return 0;
      }
    });

    setState(() {
      _deliveryOrders = orders;
      // Filter to show only pending orders by default (now sorted)
      _filteredOrders = orders.where((order) =>
      order['status'] == null ||
          order['status'] == '' ||
          order['status'] == 'pending'
      ).toList();
      _deliveryStats = stats;
      _isLoading = false;
    });
  }

  String _formatDeliveryTime(String? timeString) {
    if (timeString == null) return 'Time not set';
    return timeString;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: _currentIndex == 0 ? _buildHomePage() : _buildProfilePage(),
      bottomNavigationBar: _buildBottomNavBar(),
    );
  }

  Widget _buildHomePage() {
    return RefreshIndicator(
      onRefresh: _loadDeliveryData,
      color: const Color(0xFF193475),
      child: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // Custom App Bar with Search - Extended to overlap with stats area
          SliverAppBar(
            expandedHeight: 180,
            floating: false,
            pinned: false, // Set to false so it scrolls away completely
            elevation: 0,
            backgroundColor: const Color(0xFF193475),
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(24),
              ),
            ),
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: EdgeInsets.zero,
              background: Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF193475),
                  borderRadius: BorderRadius.vertical(
                    bottom: Radius.circular(24),
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 40, 20, 20), // Increased bottom padding to extend blue area
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Delivery Schedule List',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Container(
                          height: 48,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(24),
                            border: Border.all(color: Colors.white.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              const SizedBox(width: 16),
                              const Icon(Icons.search, color: Colors.white, size: 22),
                              const SizedBox(width: 12),
                              Expanded(
                                child: TextField(
                                  controller: _searchController,
                                  style: const TextStyle(color: Colors.white, fontSize: 16),
                                  decoration: InputDecoration(
                                    hintText: 'Search Order ID or Status',
                                    hintStyle: TextStyle(
                                      color: Colors.white.withOpacity(0.7),
                                      fontSize: 16,
                                    ),
                                    border: InputBorder.none,
                                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                                  ),
                                ),
                              ),
                              GestureDetector(
                                onTap: () => _selectDate(context),
                                child: Container(
                                  margin: const EdgeInsets.all(8),
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                      Icons.calendar_today,
                                      color: Colors.white.withOpacity(0.9),
                                      size: 18
                                  ),
                                ),
                              ),
                              if (_searchController.text.isNotEmpty || _selectedDate != null || _statusFilter != null)
                                GestureDetector(
                                  onTap: _clearAllFilters,
                                  child: Container(
                                    margin: const EdgeInsets.only(right: 10, left: 8),
                                    padding: const EdgeInsets.all(6),
                                    decoration: BoxDecoration(
                                      color: Colors.white.withOpacity(0.3),
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                        Icons.close,
                                        color: Colors.white,
                                        size: 16
                                    ),
                                  ),
                                ),
                              const SizedBox(width: 12),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // Stats Cards Section positioned to overlap
          SliverToBoxAdapter(
            child: Transform.translate(
              offset: const Offset(0, 10),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (!_isLoading) _buildStatsGrid(),
                    const SizedBox(height:24),

                    // Filter indicator
                    if (_statusFilter != null || _selectedDate != null || _searchController.text.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: Row(
                          children: [
                            Text(
                              'Filters applied: ',
                              style: TextStyle(
                                fontSize: 12,
                                color: Colors.grey[600],
                              ),
                            ),
                            if (_statusFilter != null)
                              Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: _statusFilter == 'all' ? Colors.grey[400] : _getStatusColor(_statusFilter!),
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _statusFilter == 'all' ? 'All' : _getStatusText(_statusFilter!),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            if (_selectedDate != null)
                              Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.blue[300],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  _formatDeliveryDate(_selectedDate.toString()),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            if (_searchController.text.isNotEmpty)
                              Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                decoration: BoxDecoration(
                                  color: Colors.green[300],
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Text(
                                  'Search: ${_searchController.text}',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),

                    // Today Section Header
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          _selectedDate == null ? _getSectionTitle() : _formatDeliveryDate(_selectedDate.toString()),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF1E293B),
                          ),
                        ),
                        Text(
                          'Total ${_filteredOrders.length} parts order(s)',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                ),
              ),
            ),
          ),

          // Delivery Orders List
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 0),
            sliver: _isLoading
                ? SliverToBoxAdapter(child: _buildLoadingCards())
                : _filteredOrders.isEmpty
                ? SliverToBoxAdapter(child: _buildEmptyState())
                : SliverList(
              delegate: SliverChildBuilderDelegate(
                    (context, index) => _buildDeliveryCard(_filteredOrders[index]),
                childCount: _filteredOrders.length,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Color _getStatusColor(String status) {
    switch (status) {
      case 'delivered':
        return const Color(0xFF78B9B5);
      case 'failed':
        return const Color(0xFFEF4444);
      case 'en_route':
        return const Color(0xFFFFAB5B);
      case 'picked_up':
        return const Color(0xFFC5B0CD);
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

  String _getSectionTitle() {
    if (_isDefaultPendingView) {
      return 'Upcoming Order(s)';
    } else if (_statusFilter == 'all') {
      return 'Total Order(s)';
    } else if (_statusFilter == 'picked_up') {
      return 'Picked Up Order(s)';
    } else if (_statusFilter == 'en_route') {
      return 'En Route Order(s)';
    } else if (_statusFilter == 'delivered') {
      return 'Delivered Order(s)';
    } else if (_statusFilter == 'failed') {
      return 'Failed Order(s)';
    } else {
      return 'Order(s)'; // fallback
    }
  }

  Widget _buildProfilePage() {
    return ProfilePage(mechanicData: _currentMechanic);
  }

  Widget _buildStatsGrid() {
    return GridView.count(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisCount: 2,
      mainAxisSpacing: 16,
      crossAxisSpacing: 16,
      childAspectRatio: 1.5,
      children: [
        _buildStatCard(
          'Total Parts Order',
          _deliveryStats['total']?.toString() ?? '0',
          const Color(0xFFAFBCE0),
          Icons.assignment_outlined,
          null, // No filter for total (shows all orders)
        ),
        _buildStatCard(
          'Picked Up',
          _deliveryStats['picked_up']?.toString() ?? '0',
          const Color(0xFFC5B0CD),
          Icons.inventory_2_outlined,
          'picked_up',
        ),
        _buildStatCard(
          'En Route',
          _deliveryStats['en_route']?.toString() ?? '0',
          const Color(0xFFFFAB5B),
          Icons.local_shipping_outlined,
          'en_route',
        ),
        _buildStatCard(
          'Delivered',
          _deliveryStats['delivered']?.toString() ?? '0',
          const Color(0xFF78B9B5),
          Icons.check_circle_outline,
          'delivered',
        ),
      ],
    );
  }

  Widget _buildStatCard(String title, String value, Color color, IconData icon, String? statusFilter) {
    return GestureDetector(
      onTap: () {
        if (statusFilter == null) {
          // If Total Parts Order is clicked, show all orders
          setState(() {
            _statusFilter = 'all';
            _isDefaultPendingView = false;
            _filteredOrders = _deliveryOrders; // Show all orders
          });
        } else {
          _filterByStatus(statusFilter);
          _isDefaultPendingView = false;
        }
      },
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(16),
          border: _statusFilter == statusFilter
              ? Border.all(color: Colors.white, width: 2)
              : statusFilter == null && _statusFilter == null
              ? Border.all(color: Colors.white, width: 2)
              : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 32,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: Colors.white, size: 24),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDeliveryCard(Map<String, dynamic> order) {
    final status = order['status'] as String;
    Color statusColor;
    String statusText;

    switch (status) {
      case 'delivered':
        statusColor = const Color(0xFF78B9B5);
        statusText = 'Delivered';
        break;
      case 'failed':
        statusColor = const Color(0xFFEF4444);
        statusText = 'Failed';
        break;
      case 'en_route':
        statusColor = const Color(0xFFFFAB5B);
        statusText = 'En Route';
        break;
      case 'picked_up':
        statusColor = const Color(0xFFC5B0CD);
        statusText = 'Picked Up';
        break;
      default:
        statusColor = const Color(0xFFAFBCE0);
        statusText = 'Pending';
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 15,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Date and Status Row
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${_formatDeliveryDate(order['delivery_date']?.toString())} ${_formatDeliveryTime(order['delivery_time']?.toString())}',
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF1E293B),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: statusColor,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  statusText,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Order Details
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: const Color(0xFF193475).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.receipt_long,
                  color: Color(0xFF193475),
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ORDER ID: ${order['order_number']}',
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF1E293B),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.person, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Text(
                          order['mechanic_name']?.toString() ?? 'Unknown',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        const Icon(Icons.location_on, size: 14, color: Color(0xFF64748B)),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            order['workshop_bay']?.toString() ?? 'Unknown Bay',
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          // Action Buttons
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => PartRequestDetailsPage(
                          orderData: order,
                        ),
                      ),
                    );
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF193475),
                    side: const BorderSide(color: Color(0xFF193475)),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: const Text(
                    'View Details',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: ElevatedButton(
                  onPressed: () async {
                    final result = await Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (context) => DeliveryStatusPage(
                          orderData: order,
                        ),
                      ),
                    );

                    if (result == true || result != null) {
                      _loadDeliveryData();
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF193475),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    // Change button text based on status
                    (status == 'delivered' || status == 'failed') ? 'Check Status' : 'Update Status',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingCards() {
    return Column(
      children: List.generate(3, (index) => Container(
        margin: const EdgeInsets.only(bottom: 16),
        height: 120,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Center(
          child: CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF193475)),
          ),
        ),
      )),
    );
  }

  Widget _buildEmptyState() {
    return Container(
      padding: const EdgeInsets.all(40),
      child: Column(
        children: [
          const Icon(
            Icons.inbox_outlined,
            size: 64,
            color: Color(0xFF94A3B8),
          ),
          const SizedBox(height: 16),
          const Text(
            'No deliveries assigned',
            style: TextStyle(
              fontSize: 18,
              color: Color(0xFF64748B),
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'Check back later for new orders',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF94A3B8),
            ),
          ),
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
          if (index != _currentIndex) {
            setState(() {
              _currentIndex = index;
            });
            // Navigate based on selected index
            switch (index) {
              case 0:
              // Already on home, no navigation needed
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
