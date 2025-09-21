import 'dart:ui';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'dart:io';
import 'dart:typed_data';

class PhotoItem {
  final File file;
  final String category;
  final DateTime timestamp;

  PhotoItem({
    required this.file,
    required this.category,
    required this.timestamp,
  });
}

class SupabaseConfig {
  static const String supabaseUrl = 'https://lbxhyszvziybfgkpisng.supabase.co';
  static const String supabaseAnonKey = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImxieGh5c3p2eml5YmZna3Bpc25nIiwicm9sZSI6ImFub24iLCJpYXQiOjE3NTc5ODk5NzksImV4cCI6MjA3MzU2NTk3OX0.OwCC-iQOVcpu5KF5DMPn7q8_0hL-2P8GK-jYU4roCog';

  static Future<void> initialize() async {
    await Supabase.initialize(
      url: supabaseUrl,
      anonKey: supabaseAnonKey,
    );
  }

  static SupabaseClient get client => Supabase.instance.client;
}

class AuthService {
  static final SupabaseClient _client = SupabaseConfig.client;

  // Fixed login method with better error handling
  static Future<Map<String, dynamic>?> loginMechanic({
    required String email,
    required String password,
  }) async {
    try {
      print('Attempting login for: $email');

      // First try Supabase Auth
      final response = await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );

      print('Auth response: ${response.user?.id}');
      print('Email confirmed: ${response.user?.emailConfirmedAt}');

      if (response.user != null) {
        // Get mechanic data from our custom table
        final mechanicData = await _client
            .from('mechanics')
            .select()
            .eq('email', email.trim().toLowerCase())
            .maybeSingle();

        print('Mechanic data: $mechanicData');

        if (mechanicData != null) {
          return {
            'success': true,
            'user': response.user,
            'mechanic_data': mechanicData,
          };
        } else {
          // Create mechanic record if it doesn't exist (fallback)
          await _client.from('mechanics').insert({
            'id': response.user!.id,
            'email': email.trim().toLowerCase(),
            'mechanic_name': email.split('@')[0], // Use email prefix as name
          });

          final newMechanicData = await _client
              .from('mechanics')
              .select()
              .eq('email', email.trim().toLowerCase())
              .single();

          return {
            'success': true,
            'user': response.user,
            'mechanic_data': newMechanicData,
          };
        }
      }

      return {'success': false, 'error': 'Invalid email or password'};
    } on AuthException catch (e) {
      print('Auth error: ${e.message}');

      // Handle specific auth errors
      if (e.message.contains('Email not confirmed')) {
        return {
          'success': false,
          'error': 'Please check your email and confirm your account before logging in'
        };
      } else if (e.message.contains('Invalid login credentials')) {
        return {'success': false, 'error': 'Invalid email or password'};
      } else if (e.message.contains('email') && e.message.contains('invalid')) {
        return {'success': false, 'error': 'Please enter a valid email address'};
      } else {
        return {'success': false, 'error': e.message};
      }
    } catch (e) {
      print('Login error: $e');
      return {'success': false, 'error': 'Login failed: ${e.toString()}'};
    }
  }

  // Fixed registration method - doesn't auto-login
  static Future<Map<String, dynamic>?> registerMechanic({
    required String email,
    required String password,
    required String mechanicName,
    String? phoneNumber,
  }) async {
    try {
      print('Attempting registration for: $email');

      // Validate email format before sending to Supabase
      if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$').hasMatch(email)) {
        return {'success': false, 'error': 'Invalid email format'};
      }

      // Validate password length
      if (password.length < 6) {
        return {'success': false, 'error': 'Password must be at least 6 characters long'};
      }

      // Register with Supabase Auth
      final response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
      );

      print('Registration response: ${response.user?.id}');

      if (response.user != null) {
        // Insert into mechanics table
        await _client.from('mechanics').insert({
          'id': response.user!.id,
          'email': email.trim().toLowerCase(),
          'mechanic_name': mechanicName.trim(),
          'phone_number': phoneNumber?.trim(),
        });

        print('Mechanic record created successfully');

        // Don't auto-login, just return success
        return {
          'success': true,
          'message': 'Registration successful! Please login with your credentials.',
        };
      }

      return {'success': false, 'error': 'Registration failed'};
    } on AuthException catch (e) {
      print('Registration error: ${e.message}');

      if (e.message.contains('User already registered')) {
        return {'success': false, 'error': 'An account with this email already exists'};
      } else if (e.message.contains('email') && e.message.contains('invalid')) {
        return {'success': false, 'error': 'Please enter a valid email address'};
      } else if (e.message.contains('Password')) {
        return {'success': false, 'error': 'Password must be at least 6 characters long'};
      } else {
        return {'success': false, 'error': e.message};
      }
    } catch (e) {
      print('Registration error: $e');
      return {'success': false, 'error': 'Registration failed: ${e.toString()}'};
    }
  }

  static Future<bool> logoutMechanic() async {
    try {
      await _client.auth.signOut();
      return true;
    } catch (e) {
      print('Logout error: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getCurrentMechanic() async {
    try {
      final user = _client.auth.currentUser;
      if (user != null) {
        final mechanicData = await _client
            .from('mechanics')
            .select()
            .eq('id', user.id)
            .maybeSingle();

        if (mechanicData != null) {
          return {
            'user': user,
            'mechanic_data': mechanicData,
          };
        }
      }
      return null;
    } catch (e) {
      print('Get current mechanic error: $e');
      return null;
    }
  }

  static bool isLoggedIn() {
    return _client.auth.currentUser != null;
  }
}


// Enhanced Delivery service with photo handling
class DeliveryService {
  static final SupabaseClient _client = SupabaseConfig.client;

  static Future<List<Map<String, dynamic>>> getMyDeliveryOrders({
    String? mechanicId,
  }) async {
    try {
      var query = _client.from('delivery_schedule_view').select();

      if (mechanicId != null) {
        query = query.eq('mechanic_id', mechanicId);
      }

      final response = await query.order('delivery_date', ascending: true);
      return List<Map<String, dynamic>>.from(response);
    } catch (e) {
      print('Error fetching delivery orders: $e');
      return [];
    }
  }

// Enhanced saveDeliveryProof with detailed error logging
  static Future<bool> saveDeliveryProof({
    required String orderNumber,
    required String status,
    List<Offset>? signaturePoints,
    String? notes,
    String? failureReason,
    List<PhotoItem>? photos,
  }) async {
    try {
      print('=== Starting saveDeliveryProof ===');
      print('Order Number: $orderNumber');
      print('Status: $status');
      print('Has signature: ${signaturePoints?.isNotEmpty ?? false}');
      print('Has photos: ${photos?.isNotEmpty ?? false}');
      print('Notes: $notes');
      print('Failure reason: $failureReason');

      final now = DateTime.now().toUtc().add(const Duration(hours: 8));
      final user = _client.auth.currentUser;

      if (user == null) {
        print('ERROR: User not authenticated');
        return false;
      }
      print('User authenticated: ${user.id}');

      // Get the order details
      print('Fetching order details...');
      final orderResponse = await _client
          .from('delivery_orders')
          .select('id, mechanic_id')
          .eq('order_number', orderNumber)
          .single();

      final orderId = orderResponse['id'];
      final mechanicId = orderResponse['mechanic_id'];
      print('Order ID: $orderId, Mechanic ID: $mechanicId');

      // Convert signature points to JSON if available
      Map<String, dynamic>? signatureJson;
      if (signaturePoints != null && signaturePoints.isNotEmpty) {
        print('Processing signature points...');
        signatureJson = {
          'points': signaturePoints.map((point) {
            if (point == Offset.infinite) {
              return {'isInfinite': true};
            } else {
              return {
                'x': point.dx,
                'y': point.dy,
                'isInfinite': false
              };
            }
          }).toList(),
          'timestamp': now.toIso8601String(),
        };
        print('Signature JSON created with ${signaturePoints.length} points');
      }

      // Process photos
      List<Map<String, dynamic>> photoRecords = [];
      if (photos != null && photos.isNotEmpty) {
        print('Processing ${photos.length} photos...');

        for (int i = 0; i < photos.length; i++) {
          final photo = photos[i];
          try {
            print('Processing photo $i: ${photo.category}');

            // Check if file exists and is readable
            if (!await photo.file.exists()) {
              print('ERROR: Photo file does not exist: ${photo.file.path}');
              continue;
            }

            final photoBytes = await photo.file.readAsBytes();
            print('Photo $i size: ${photoBytes.length} bytes');

            final timestamp = DateTime.now().millisecondsSinceEpoch;
            final categorySlug = photo.category.toLowerCase()
                .replaceAll(' ', '_')
                .replaceAll(RegExp(r'[^a-z0-9_]'), '');
            final photoFileName = '${mechanicId}/${orderNumber}_${categorySlug}_${timestamp}_$i.jpg';

            print('Uploading photo to: $photoFileName');

            // Try to upload to storage
            final uploadResponse = await _client.storage
                .from('delivery-photos')
                .uploadBinary(photoFileName, photoBytes);

            print('Upload response: $uploadResponse');

            final photoUrl = _client.storage
                .from('delivery-photos')
                .getPublicUrl(photoFileName);

            print('Photo URL: $photoUrl');

            photoRecords.add({
              'order_id': orderId,
              'photo_url': photoUrl,
              'photo_category': photo.category,
              'photo_timestamp': photo.timestamp.toUtc().add(const Duration(hours: 8)).toIso8601String(),
              'file_size': photoBytes.length,
              'file_type': 'image/jpeg',
            });

            print('Photo $i processed successfully');
          } catch (photoError) {
            print('ERROR uploading photo $i: $photoError');
            // Continue with other photos
          }
        }
      }

      // Prepare update data for delivery_orders
      Map<String, dynamic> updateData = {
        'status': status,
        'updated_at': now.toIso8601String(),
      };

      if (notes != null && notes.isNotEmpty) {
        updateData['delivery_notes'] = notes;
      }

      if (signatureJson != null) {
        updateData['signature_points'] = signatureJson;
      }

      if (status == 'delivered') {
        updateData['delivered_at'] = now.toIso8601String();
        updateData['confirmed_at'] = now.toIso8601String();
      } else if (status == 'failed') {
        updateData['failed_at'] = now.toIso8601String();
        updateData['confirmed_at'] = now.toIso8601String();
        if (failureReason != null && failureReason.isNotEmpty) {
          updateData['failure_reason'] = failureReason;
        }
      }

      print('Update data: $updateData');

      // Update the main delivery order
      print('Updating delivery order...');
      await _client
          .from('delivery_orders')
          .update(updateData)
          .eq('order_number', orderNumber);

      print('Delivery order updated successfully');

      // Insert photo records if any
      if (photoRecords.isNotEmpty) {
        print('Inserting ${photoRecords.length} photo records...');
        print('Photo records: $photoRecords');

        await _client
            .from('delivery_photos')
            .insert(photoRecords);

        print('Photo records inserted successfully');
      }

      print('=== saveDeliveryProof completed successfully ===');
      return true;

    } catch (e, stackTrace) {
      print('=== ERROR in saveDeliveryProof ===');
      print('Error: $e');
      print('Stack trace: $stackTrace');
      return false;
    }
  }
// Helper function to convert signature points to JSON
  static Map<String, dynamic> _signaturePointsToJson(List<Offset> points) {
    return {
      'points': points.map((point) {
        if (point == Offset.infinite) {
          return {'isInfinite': true};
        } else {
          return {
            'x': point.dx,
            'y': point.dy,
            'isInfinite': false
          };
        }
      }).toList(),
      'timestamp': DateTime.now().toIso8601String(),
    };
  }

// Helper function to generate signature image bytes
  static Future<Uint8List> _generateSignatureImageBytes(List<Offset> signaturePoints) async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    final size = const Size(400, 200);

    // White background
    canvas.drawRect(
      Rect.fromLTWH(0, 0, size.width, size.height),
      Paint()..color = Colors.white,
    );

    // Draw signature
    Paint paint = Paint()
      ..color = const Color(0xFF1E293B)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0
      ..style = PaintingStyle.stroke;

    Path path = Path();
    for (int i = 0; i < signaturePoints.length; i++) {
      if (signaturePoints[i] != Offset.infinite) {
        if (i == 0 || (i > 0 && signaturePoints[i - 1] == Offset.infinite)) {
          path.moveTo(signaturePoints[i].dx, signaturePoints[i].dy);
        } else {
          path.lineTo(signaturePoints[i].dx, signaturePoints[i].dy);
        }
      }
    }

    canvas.drawPath(path, paint);

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.width.toInt(), size.height.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    return byteData!.buffer.asUint8List();
  }

// Enhanced getDeliveryProof with proper photo and signature loading
  static Future<Map<String, dynamic>?> getDeliveryProof(String orderNumber) async {
    try {
      print('=== DELIVERY PROOF LOOKUP DEBUG ===');
      print('Looking for order: $orderNumber');

      // First try to get from delivery_orders table (main table with proof data)
      Map<String, dynamic>? response;

      try {
        print('Trying delivery_orders table...');
        response = await _client
            .from('delivery_orders')
            .select()
            .eq('order_number', orderNumber)
            .single();
        print('Found in delivery_orders: ${response != null}');
      } catch (e) {
        print('Not found in delivery_orders: $e');
      }

      // If not found in delivery_orders, try delivery_schedule_view as fallback
      if (response == null) {
        try {
          print('Trying delivery_schedule_view as fallback...');
          response = await _client
              .from('delivery_schedule_view')
              .select()
              .eq('order_number', orderNumber)
              .single();
          print('Found in delivery_schedule_view: ${response != null}');
        } catch (e) {
          print('Not found in delivery_schedule_view: $e');
          return null;
        }
      }

      if (response != null) {
        // Get the order ID to fetch related photos
        final orderId = response['id'] ?? response['order_id'];
        print('Using order ID: $orderId');

        // Fetch photos from delivery_photos table
        try {
          final photosResponse = await _client
              .from('delivery_photos')
              .select('*')
              .eq('order_id', orderId)
              .order('photo_timestamp', ascending: true);

          // Add photos data to the response
          response['photos_data'] = photosResponse;

          print('=== DELIVERY PROOF PHOTOS DEBUG ===');
          print('Order ID: $orderId');
          print('Photos found: ${photosResponse.length}');
          print('Photos data: $photosResponse');
        } catch (photoError) {
          print('Error fetching photos: $photoError');
          response['photos_data'] = [];
        }

        print('=== DELIVERY PROOF FINAL DEBUG ===');
        print('Response keys: ${response.keys.toList()}');
        print('Status: ${response['status']}');
        print('Has signature_points: ${response['signature_points'] != null}');
        print('Has delivery_notes: ${response['delivery_notes'] != null}');
      }

      return response;
    } catch (e) {
      print('Error fetching delivery proof: $e');
      return null;
    }
  }
  static Future<Map<String, List<Map<String, dynamic>>>> getOrdersByStatus({
    String? mechanicId,
  }) async {
    try {
      var query = _client.from('delivery_schedule_view').select();

      if (mechanicId != null) {
        query = query.eq('mechanic_id', mechanicId);
      }

      final response = await query.order('delivery_date', ascending: true);

      Map<String, List<Map<String, dynamic>>> groupedOrders = {
        'pending': [],
        'picked_up': [],
        'en_route': [],
        'delivered': [],
        'failed': [],
      };

      for (var order in response) {
        final status = order['status'] as String;
        if (groupedOrders.containsKey(status)) {
          groupedOrders[status]!.add(order);
        }
      }

      return groupedOrders;
    } catch (e) {
      print('Error fetching orders by status: $e');
      return {};
    }
  }

  // Enhanced updateDeliveryStatus with timestamp updates
  static Future<bool> updateDeliveryStatus({
    required String orderNumber,
    required String newStatus,
    String? notes,
  }) async {
    try {
      Map<String, dynamic> updateData = {
        'status': newStatus,
        'updated_at': DateTime.now().toIso8601String(),
      };

      final now = DateTime.now().toUtc().add(const Duration(hours: 8));

      switch (newStatus) {
        case 'picked_up':
          updateData['picked_up_at'] = now.toIso8601String();
          break;
        case 'en_route':
          updateData['en_route_at'] = now.toIso8601String();
          break;
        case 'delivered':
          updateData['delivered_at'] = now.toIso8601String();
          updateData['confirmed_at'] = now.toIso8601String();
          break;
        case 'failed':
          updateData['failed_at'] = now.toIso8601String();
          updateData['confirmed_at'] = now.toIso8601String();
          break;
      }

      if (notes != null && notes.isNotEmpty) {
        updateData['delivery_notes'] = notes;
      }

      await _client
          .from('delivery_orders')
          .update(updateData)
          .eq('order_number', orderNumber);

      return true;
    } catch (e) {
      print('Error updating delivery status: $e');
      return false;
    }
  }

  static Future<bool> completeDelivery({
    required String orderNumber,
    required String signatureData,
    String? notes,
    List<PhotoItem>? photos,
    DateTime? timestamp,
  }) async {
    try {
      final now = DateTime.now().toUtc().add(const Duration(hours: 8));

      await _client
          .from('delivery_orders')
          .update({
        'status': 'delivered',
        'signature_data': signatureData,
        'delivery_notes': notes,
        'delivered_at': now.toIso8601String(),
        'confirmed_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      })
          .eq('order_number', orderNumber);

      return true;
    } catch (e) {
      print('Error completing delivery: $e');
      return false;
    }
  }

  static Future<bool> failDelivery({
    required String orderNumber,
    required String failureReason,
    String? notes,
    List<PhotoItem>? photos,
    DateTime? timestamp,
  }) async {
    try {
      final now = DateTime.now().toUtc().add(const Duration(hours: 8));

      await _client
          .from('delivery_orders')
          .update({
        'status': 'failed',
        'failure_reason': failureReason,
        'delivery_notes': notes,
        'failed_at': now.toIso8601String(),
        'confirmed_at': now.toIso8601String(),
        'updated_at': now.toIso8601String(),
      })
          .eq('order_number', orderNumber);

      return true;
    } catch (e) {
      print('Error failing delivery: $e');
      return false;
    }
  }

  static Future<Map<String, dynamic>?> getOrderDetails(String orderNumber) async {
    try {
      print('=== getOrderDetails: Attempting primary query ===');
      // Updated query - removed image_path since we dropped it from parts table
      final response = await _client
          .from('delivery_orders')
          .select('''
            *,
            order_parts!inner (
              id,
              quantity,
              part_id,
              part_description,
              parts (
                id,
                part_name,
                sku_number,
                brand,
                description,
                car_type,
                manufacturer,
                country_of_manufacture,
                category,
                icon_name
              )
            )
          ''')
          .eq('order_number', orderNumber)
          .single();

      print('=== getOrderDetails: Primary query successful ===');
      print('Response keys: ${response.keys.toList()}');
      print('order_parts data: ${response['order_parts']}');
      return response;
    } catch (e) {
      print('Error fetching order details with parts: $e');
      // Enhanced fallback - try without parts join first
      try {
        print('=== getOrderDetails: Trying enhanced fallback ===');
        final fallbackResponse = await _client
            .from('delivery_orders')
            .select('''
              *,
              order_parts (
                id,
                quantity,
                part_id,
                part_description
              )
            ''')
            .eq('order_number', orderNumber)
            .single();

        print('=== getOrderDetails: Enhanced fallback successful ===');
        print('Fallback response keys: ${fallbackResponse.keys.toList()}');
        return fallbackResponse;
      } catch (fallbackError) {
        print('Error with enhanced fallback query: $fallbackError');
        // Final fallback to old structure
        try {
          print('=== getOrderDetails: Using final fallback ===');
          final oldResponse = await _client
              .from('delivery_schedule_view')
              .select()
              .eq('order_number', orderNumber)
              .single();

          print('=== getOrderDetails: Final fallback successful ===');
          print('Old response keys: ${oldResponse.keys.toList()}');
          return oldResponse;
        } catch (oldError) {
          print('Error with old fallback query: $oldError');
          return null;
        }
      }
    }
  }

  static Future<Map<String, int>> getMyDeliveryStats({required String mechanicId}) async {
    try {
      final response = await _client
          .from('delivery_orders')
          .select('status')
          .eq('mechanic_id', mechanicId);

      Map<String, int> stats = {
        'total': response.length,
        'pending': 0,
        'picked_up': 0,
        'en_route': 0,
        'delivered': 0,
        'failed': 0,
      };

      for (var order in response) {
        final status = order['status'] as String;
        stats[status] = (stats[status] ?? 0) + 1;
      }

      return stats;
    } catch (e) {
      print('Error fetching delivery stats: $e');
      return {'total': 0, 'pending': 0, 'picked_up': 0, 'en_route': 0, 'delivered': 0, 'failed': 0};
    }
  }
}

class PartImageService {
  static final SupabaseClient _client = SupabaseConfig.client;

  // Fetch all images for a specific part from the part_images table
  static Future<List<String>> getPartImageUrls(String partId) async {
    try {
      print('Fetching images for part ID: $partId');

      // Try to parse as UUID first, if it fails, treat as integer ID
      bool isValidUuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false).hasMatch(partId);

      late final List<Map<String, dynamic>> response;

      if (isValidUuid) {
        print('Using UUID format for part_id: $partId');
        response = await _client
            .from('part_images')
            .select('image_url, is_primary, image_order')
            .eq('part_id', partId)
            .order('image_order', ascending: true);
      } else {
        print('Using integer format for part_id: $partId, converting to int');
        // If part_images.part_id is actually an integer, convert the string to int
        final intPartId = int.tryParse(partId);
        if (intPartId == null) {
          print('Invalid part ID format: $partId');
          return [];
        }

        response = await _client
            .from('part_images')
            .select('image_url, is_primary, image_order')
            .eq('part_id', intPartId)
            .order('image_order', ascending: true);
      }

      if (response.isEmpty) {
        print('No images found for part ID: $partId');
        return [];
      }

      List<String> imageUrls = [];
      for (var imageData in response) {
        String imageUrl = imageData['image_url'];

        // If it's not a full URL, construct the Supabase storage URL
        if (!imageUrl.startsWith('http')) {
          imageUrl = _client.storage
              .from('parts')
              .getPublicUrl(imageUrl);
        }

        imageUrls.add(imageUrl);
        print('Added image URL: $imageUrl');
      }

      return imageUrls;
    } catch (e) {
      print('Error fetching part images: $e');
      return [];
    }
  }

  // Get the primary image for a part, with fallback to the first available image
  static Future<String?> getPrimaryImageUrl(String partId) async {
    try {
      print('Fetching primary image for part ID: $partId');

      // First, try to get the image marked as primary
      final primaryResponse = await _client
          .from('part_images')
          .select('image_url')
          .eq('part_id', partId)
          .eq('is_primary', true)
          .maybeSingle();

      if (primaryResponse != null && primaryResponse['image_url'] != null) {
        print('Found primary image for part ID: $partId');
        String imageUrl = primaryResponse['image_url'];
        if (!imageUrl.startsWith('http')) {
          imageUrl = _client.storage.from('parts').getPublicUrl(imageUrl);
        }
        return imageUrl;
      }

      // If no primary image, get the first image available, ordered by 'image_order'
      print('No primary image found, falling back to first available image for part ID: $partId');

      // Try to parse as UUID first, if it fails, treat as integer ID
      bool isValidUuid = RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$', caseSensitive: false).hasMatch(partId);

      late final Map<String, dynamic>? fallbackResponse;

      if (isValidUuid) {
        fallbackResponse = await _client
            .from('part_images')
            .select('image_url')
            .eq('part_id', partId)
            .order('image_order', ascending: true)
            .limit(1)
            .maybeSingle();
      } else {
        final intPartId = int.tryParse(partId);
        if (intPartId == null) {
          print('Invalid part ID format for fallback: $partId');
          return null;
        }
        fallbackResponse = await _client
            .from('part_images')
            .select('image_url')
            .eq('part_id', intPartId)
            .order('image_order', ascending: true)
            .limit(1)
            .maybeSingle();
      }


      if (fallbackResponse != null && fallbackResponse['image_url'] != null) {
        print('Found fallback image for part ID: $partId');
        String imageUrl = fallbackResponse['image_url'];
        if (!imageUrl.startsWith('http')) {
          imageUrl = _client.storage.from('parts').getPublicUrl(imageUrl);
        }
        return imageUrl;
      }

      print('No images found for part ID: $partId');
      return null;
    } catch (e) {
      print('Error fetching primary image for part ID $partId: $e');
      return null;
    }
  }
}