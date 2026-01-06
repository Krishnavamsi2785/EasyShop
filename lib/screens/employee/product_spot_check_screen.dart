import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../services/db_service.dart';
import '../../services/auth_service.dart'; // To get current employee's businessId

class ProductSpotCheckScreen extends StatefulWidget {
  const ProductSpotCheckScreen({super.key});

  @override
  State<ProductSpotCheckScreen> createState() => _ProductSpotCheckScreenState();
}

class _ProductSpotCheckScreenState extends State<ProductSpotCheckScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );
  
  bool _isLoading = false;
  Map<String, dynamic>? _scannedProduct;
  List<Map<String, dynamic>> _recentSales = [];
  bool _hasChecked = false; // To show "No sales found" message

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleScan(BarcodeCapture capture) async {
    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue == null) continue;
      final String code = barcode.rawValue!;
      _checkProduct(code);
      break; // Only one at a time
    }
  }

  Future<void> _checkProduct(String qrCode) async {
    if (_isLoading) return;
    setState(() { 
      _isLoading = true; 
      _scannedProduct = null;
      _recentSales = [];
      _hasChecked = false;
    });

    try {
      // Decode QR: businessId|productId
      String? businessId;
      String? productId;

      if (qrCode.contains('|')) {
        final parts = qrCode.split('|');
        if (parts.length >= 2) {
          businessId = parts[0].trim();
          productId = parts[1].trim();
        }
      }
      
      // Fallback
      if (productId == null) productId = qrCode;

      if (businessId == null) {
         throw Exception('Invalid Product QR');
      }

      // 1. Fetch Product Details
      // Note: Product might be deleted from inventory after sale, so this might return null.
      final productDoc = await context.read<DbService>().getProductDetails(businessId, productId);
      
      Map<String, dynamic> productInfo = {};
      
      if (productDoc != null && productDoc.exists) {
         productInfo = productDoc.data() as Map<String, dynamic>;
      } 
      
      // 2. Check Recent Sales
      final sales = await context.read<DbService>().findRecentOrdersWithProduct(businessId, productId);

      // If product doc is missing (deleted) BUT sales exist, use sales data to populate info
      if (productInfo.isEmpty && sales.isNotEmpty) {
         // Find the item details from the first matching order
         final order = sales.first;
         final items = (order['items'] as List<dynamic>?) ?? [];
         final itemConfig = items.firstWhere((i) => i['productId'] == productId, orElse: () => null);
         
         if (itemConfig != null) {
           productInfo = {
             'productName': itemConfig['name'],
             'price': itemConfig['price'],
             // 'imageUrl': itemConfig['imageUrl'], // If stored in order
             'isDeleted': true, // Flag to show "PAID MODE"
           };
         }
      }

      if (productInfo.isEmpty) {
        throw Exception('Product Not Found (Invalid or Never Sold)');
      }

      setState(() {
        _scannedProduct = {
          ...productInfo,
          'id': productId, 
          'businessId': businessId
        };
        _recentSales = sales;
        _hasChecked = true;
        _isLoading = false;
      });

    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${e.toString()}')));
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Product Spot Check', style: GoogleFonts.outfit()),
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on),
            onPressed: () => _controller.toggleTorch(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Camera
          SizedBox(
            height: 250,
            width: double.infinity,
            child: MobileScanner(
              controller: _controller,
              onDetect: _handleScan,
            ),
          ),
          
          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : !_hasChecked 
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.search, size: 60, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text('Scan a product to check payment status', style: GoogleFonts.outfit(fontSize: 16, color: Colors.grey)),
                      ],
                    )
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // Product Card
                        Card(
                          elevation: 2,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Row(
                              children: [
                                Container(
                                  width: 80, height: 80,
                                  decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(8)),
                                  child: _scannedProduct!['imageUrl'] != null 
                                      ? ClipRRect(borderRadius: BorderRadius.circular(8), child: CachedNetworkImage(imageUrl: _scannedProduct!['imageUrl'], fit: BoxFit.cover))
                                      : const Icon(Icons.image),
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(_scannedProduct!['productName'], style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold)),
                                      Text('Price: ₹${_scannedProduct!['price']}', style: GoogleFonts.outfit(fontSize: 16, color: Colors.green[700])),
                                      if (_scannedProduct!['isDeleted'] == true)
                                         Container(
                                           margin: const EdgeInsets.only(top: 8),
                                           padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                           decoration: BoxDecoration(
                                             color: Colors.green,
                                             borderRadius: BorderRadius.circular(4)
                                           ),
                                           child: const Text('PAID MODE (Sold)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12)),
                                         )
                                    ],
                                  )
                                )
                              ],
                            ),
                          ),
                        ),
                        
                        const SizedBox(height: 24),
                        Text('Recent Sales (Last 24h)', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
                        const SizedBox(height: 8),

                        if (_recentSales.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(color: Colors.red[50], borderRadius: BorderRadius.circular(12), border: Border.all(color: Colors.red[100]!)),
                            child: Row(
                              children: [
                                const Icon(Icons.warning_amber_rounded, color: Colors.red),
                                const SizedBox(width: 12),
                                Expanded(child: Text('No record of this item being sold recently.', style: GoogleFonts.outfit(color: Colors.red[900], fontWeight: FontWeight.w500))),
                              ],
                            ),
                          )
                        else
                          ..._recentSales.map((order) {
                            final date = (order['createdAt'] as Timestamp).toDate();
                            final timeAgo = DateTime.now().difference(date);
                            String timeString = '${timeAgo.inMinutes} mins ago';
                            if (timeAgo.inHours > 0) timeString = '${timeAgo.inHours} hours ago';
                            
                            final status = order['status'];
                            final isVerified = status == 'VERIFIED';

                            return Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              color: isVerified ? Colors.green[50] : Colors.blue[50],
                              child: ListTile(
                                leading: Icon(isVerified ? Icons.verified : Icons.payment, color: isVerified ? Colors.green : Colors.blue),
                                title: Text('Order #${order['orderId'].toString().split('-').last}'),
                                subtitle: Text('Sold $timeString'),
                                trailing: Chip(
                                  label: Text(status, style: const TextStyle(color: Colors.white, fontSize: 10)),
                                  backgroundColor: isVerified ? Colors.green : Colors.blue,
                                ),
                              ),
                            );
                          }).toList()
                      ],
                    ),
                  )
          )
        ],
      ),
    );
  }
}
