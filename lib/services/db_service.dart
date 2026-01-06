import 'dart:typed_data';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

class DbService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  Future<String?> uploadProductImage(String uid, Uint8List fileBytes, String fileName) async {
    try {
      final ref = _storage.ref().child('product_images/$uid/${DateTime.now().millisecondsSinceEpoch}_$fileName');
      final uploadTask = await ref.putData(fileBytes);
      return await uploadTask.ref.getDownloadURL();

    } catch (e) {
      return null;
    }
  }

  Future<void> saveBusinessDetails(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).set({
      ...data,
      'role': 'business',
      'isStoreOpen': true,
      'isUpiEnabled': true,
      'workingHours': '09:00 AM - 09:00 PM',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateBusinessDetails(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateBusinessSettings(String uid, Map<String, dynamic> settings) async {
    await _db.collection('users').doc(uid).update({
      ...settings,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> saveCustomerDetails(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).set({
      ...data,
      'role': 'customer',
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateCustomerDetails(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).update({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addProduct(String uid, Map<String, dynamic> productData) async {
    // Determine the product ID: use provided 'productNumber' or generate a new Doc ID
    final productId = productData['productNumber'] as String? ?? _db.collection('users').doc().id;
    
    await _db
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(productId)
        .set({
      ...productData,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> addProducts(String uid, List<Map<String, dynamic>> products) async {
    final batch = _db.batch();
    final collection = _db.collection('users').doc(uid).collection('products');

    for (var product in products) {
      // Use productNumber as ID if available, otherwise auto-generate
      final productId = product['productNumber'] as String? ?? collection.doc().id;
      final docRef = collection.doc(productId);
      
      batch.set(docRef, {
        ...product,
        'createdAt': FieldValue.serverTimestamp(),
      });
    }

    await batch.commit();
  }

  Future<void> deleteProduct(String uid, String productId) async {
    await _db
        .collection('users')
        .doc(uid)
        .collection('products')
        .doc(productId)
        .delete();
  }

  Future<void> deleteProducts(String uid, List<String> productIds) async {
    final batch = _db.batch();
    for (var id in productIds) {
      final ref = _db
          .collection('users')
          .doc(uid)
          .collection('products')
          .doc(id);
      batch.delete(ref);
    }
    await batch.commit();
  }

  Stream<QuerySnapshot> getBusinessProducts(String uid) {
    return _db
        .collection('users')
        .doc(uid)
        .collection('products')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<DocumentSnapshot?> getProductDetails(String businessId, String productId) async {
    try {
      return await _db
          .collection('users')
          .doc(businessId)
          .collection('products')
          .doc(productId)
          .get();
    } catch (e) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> getBusinessDetails(String uid) async {
    try {
      DocumentSnapshot doc = await _db.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        return doc.data() as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<String?> getUserRole(String uid) async {
    try {
      DocumentSnapshot doc = await _db.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        // Check if account is disabled (specifically for employees)
        if (data['isDisabled'] == true) {
          return 'disabled';
        }
        return data['role'] as String?;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // --- Employee Management ---

  Future<void> saveEmployeeDetails(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).set({
      ...data,
      'role': 'employee',
      'isDisabled': false,
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot> getEmployees(String businessId) {
    return _db
        .collection('users')
        .where('role', isEqualTo: 'employee')
        .where('businessId', isEqualTo: businessId)
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Future<void> updateEmployeeStatus(String uid, bool isDisabled) async {
    await _db.collection('users').doc(uid).update({
      'isDisabled': isDisabled,
    });
  }

  // --- Payment Details ---

  Future<void> savePaymentDetails(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).set({
      ...data,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<Map<String, dynamic>?> getPaymentDetails(String uid) async {
    try {
      DocumentSnapshot doc = await _db.collection('users').doc(uid).get();
      if (doc.exists && doc.data() != null) {
        final data = doc.data() as Map<String, dynamic>;
        // Return only payment related fields if needed, or the whole doc 
        // For now, simpler to just return the doc data
        return data; 
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  // --- Order & Verification ---

  Future<void> saveOrder(String orderId, Map<String, dynamic> orderData) async {
    await _db.collection('orders').doc(orderId).set({
      ...orderData,
      'status': 'PAID', // Initial status
      'createdAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateProductStock(String businessId, String productId, int quantityChange) async {
    // Delete the product from the 'products' collection
    // This removes it from the Business Dashboard (Inventory).
    try {
      await _db
          .collection('users')
          .doc(businessId)
          .collection('products')
          .doc(productId)
          .delete();
    } catch (e) {
      print('Error deleting product from inventory: $e');
    }
  }

  Future<Map<String, dynamic>?> getOrder(String orderId) async {
    try {
      DocumentSnapshot doc = await _db.collection('orders').doc(orderId).get();
      if (doc.exists && doc.data() != null) {
        return doc.data() as Map<String, dynamic>;
      }
      return null;
    } catch (e) {
      return null;
    }
  }

  Future<void> verifyOrder(String orderId, String employeeId) async {
    await _db.collection('orders').doc(orderId).update({
      'status': 'VERIFIED',
      'verifiedAt': FieldValue.serverTimestamp(),
      'verifiedBy': employeeId,
    });
  }

  Future<void> logEmployeeAction(Map<String, dynamic> actionData) async {
    await _db.collection('employee_logs').add({
      ...actionData,
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Stream<DocumentSnapshot> getOrderStream(String orderId) {
    return _db.collection('orders').doc(orderId).snapshots();
  }

  Stream<QuerySnapshot> getBusinessOrders(String businessId) {
    return _db
        .collection('orders')
        .where('businessId', isEqualTo: businessId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .handleError((e) {
           print('Query Error: $e'); 
           return e;
        });
  }

  Stream<QuerySnapshot> getCustomerOrders(String userId) {
    return _db
        .collection('orders')
        .where('userId', isEqualTo: userId)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .handleError((e) {
           print('Query Error: $e'); 
           return e;
        });
  }

  Future<List<Map<String, dynamic>>> findRecentOrdersWithProduct(String businessId, String productId) async {
    // Look back 24 hours (Client side filter)
    final since = DateTime.now().subtract(const Duration(hours: 24));
    
    try {
      // Simplified query to avoid Composite Index requirements
      // Just fetch recent 100 orders for this business
      final query = await _db
          .collection('orders')
          .where('businessId', isEqualTo: businessId)
          .orderBy('createdAt', descending: true)
          .limit(100)
          .get();

      final List<Map<String, dynamic>> matches = [];

      for (var doc in query.docs) {
        final data = doc.data();
        
        // Filter by date manually to be safe
        // final createdAt = (data['createdAt'] as Timestamp).toDate();
        // if (createdAt.isBefore(since)) continue; 

        final items = (data['items'] as List<dynamic>?) ?? [];
        
        // Check if product is in this order
        bool found = false;
        for (var item in items) {
          if (item['productId'] == productId) {
            found = true;
            break;
          }
        }

        if (found) {
          matches.add(data);
        }
      }
      return matches;
    } catch (e) {
      print('Spot Check Error: $e');
      return [];
    }
  }

  Future<Map<String, dynamic>> getEmployeeDailyStats(String employeeId) async {
    final now = DateTime.now();
    final startOfToday = DateTime(now.year, now.month, now.day);
    
    try {
      final query = await _db
          .collection('employee_logs')
          .where('employeeId', isEqualTo: employeeId)
          .where('timestamp', isGreaterThanOrEqualTo: startOfToday)
          .get();

      int verifications = 0;
      int spotChecks = 0;
      DateTime? lastActive;

      for (var doc in query.docs) {
        final data = doc.data();
        final type = data['type'];
        if (type == 'ORDER_VERIFICATION') verifications++;
        if (type == 'SPOT_CHECK') spotChecks++;
        
        final ts = (data['timestamp'] as Timestamp).toDate();
        if (lastActive == null || ts.isAfter(lastActive)) {
          lastActive = ts;
        }
      }

      return {
        'verifications': verifications,
        'spotChecks': spotChecks,
        'lastActive': lastActive,
      };
    } catch (e) {
      return {
        'verifications': 0,
        'spotChecks': 0,
        'lastActive': null,
      };
    }
  }

  Future<Map<String, dynamic>?> getEmployeeWithBusiness(String uid) async {
    final employeeDoc = await _db.collection('users').doc(uid).get();
    if (!employeeDoc.exists) return null;
    
    final employeeData = employeeDoc.data() as Map<String, dynamic>;
    final businessId = employeeData['businessId'];
    
    if (businessId != null) {
      final businessDoc = await _db.collection('users').doc(businessId).get();
      if (businessDoc.exists) {
        final businessData = businessDoc.data() as Map<String, dynamic>;
        employeeData['businessName'] = businessData['businessName'];
      }
    }
    
    return employeeData;
  }

  Future<Map<String, dynamic>> getCustomerInsights(String userId) async {
    try {
      final query = await _db
          .collection('orders')
          .where('userId', isEqualTo: userId)
          .get();

      double totalSpent = 0;
      int totalOrders = query.docs.length;
      double totalSavings = 0; // Placeholder for now

      for (var doc in query.docs) {
        final data = doc.data();
        totalSpent += (data['totalAmount'] ?? 0).toDouble();
        // If we had individual item discounts, we could sum them here
      }

      return {
        'totalSpent': totalSpent,
        'totalOrders': totalOrders,
        'totalSavings': totalSavings,
      };
    } catch (e) {
      return {
        'totalSpent': 0,
        'totalOrders': 0,
        'totalSavings': 0,
      };
    }
  }

  Future<Map<String, dynamic>> getSettlementSummary(String businessId) async {
    try {
      final query = await _db
          .collection('orders')
          .where('businessId', isEqualTo: businessId)
          .where('status', isEqualTo: 'PAID')
          .get();

      double totalSales = 0;
      int totalOrders = query.docs.length;

      for (var doc in query.docs) {
        final data = doc.data();
        totalSales += (data['totalAmount'] ?? 0).toDouble();
      }

      return {
        'totalSales': totalSales,
        'totalOrders': totalOrders,
        'pendingSettlement': totalSales * 0.98, // Assuming 2% fee
      };
    } catch (e) {
      return {
        'totalSales': 0,
        'totalOrders': 0,
        'pendingSettlement': 0,
      };
    }
  }
}
