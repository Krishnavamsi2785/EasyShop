import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import '../../services/db_service.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_card.dart';
import 'exit_approved_screen.dart';
import 'package:crypto/crypto.dart';
import 'dart:convert';

class UnifiedScannerScreen extends StatefulWidget {
  const UnifiedScannerScreen({super.key});

  @override
  State<UnifiedScannerScreen> createState() => _UnifiedScannerScreenState();
}

class _UnifiedScannerScreenState extends State<UnifiedScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );

  bool _isProcessing = false;
  String? _errorMessage;
  bool _isInvalidReceipt = false;
  bool _isOrderVerified = false;
  Map<String, dynamic>? _orderData;
  Map<String, dynamic>? _scannedProduct;
  List<Map<String, dynamic>> _recentSales = [];
  bool _isPaidMode = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _resetState() {
    setState(() {
      _isProcessing = false;
      _orderData = null;
      _isOrderVerified = false;
      _scannedProduct = null;
      _recentSales = [];
      _errorMessage = null;
      _isInvalidReceipt = false;
      _isPaidMode = false;
    });
  }

  void _handleScan(BarcodeCapture capture) async {
    if (_isProcessing) return;
    final List<Barcode> barcodes = capture.barcodes;
    for (final barcode in barcodes) {
      if (barcode.rawValue == null) continue;
      _processCode(barcode.rawValue!.trim());
      break; 
    }
  }

  Future<void> _processCode(String code) async {
    setState(() {
       _isProcessing = true;
       _orderData = null;
       _scannedProduct = null;
    });

    try {
      if (code.startsWith('ORDER|')) {
        final parts = code.split('|');
        if (parts.length >= 7) {
          final orderId = parts[1];
          final businessId = parts[2];
          final amount = parts[3];
          final itemCount = parts[4];
          final timestamp = parts[5];
          final checksum = parts[6];

          const secret = 'EASYSHOP_SECRET_2026';
          final rawData = '$orderId|$businessId|$amount|$itemCount|$timestamp|$secret';
          final computedChecksum = sha256.convert(utf8.encode(rawData)).toString().substring(0, 10);

          if (checksum != computedChecksum) {
            setState(() {
              _isInvalidReceipt = true;
              _errorMessage = 'TAMPERED RECEIPT DETECTED';
              _isProcessing = false;
            });
            await context.read<DbService>().logEmployeeAction({
              'type': 'SECURITY_INCIDENT',
              'severity': 'HIGH',
              'employeeId': context.read<AuthService>().currentUser?.uid ?? 'Unknown',
              'reason': 'QR Checksum Mismatch',
              'rawData': code,
            });
            return;
          }

          final ts = int.tryParse(timestamp) ?? 0;
          if (DateTime.now().millisecondsSinceEpoch - ts > 86400000) {
            setState(() {
              _isInvalidReceipt = true;
              _errorMessage = 'RECEIPT EXPIRED (Over 24h)';
              _isProcessing = false;
            });
            return;
          }
          await _verifyOrder(orderId);
        } else if (parts.length >= 2) {
          await _verifyOrder(parts[1]);
        }
      } else {
        String businessId = '';
        String productId = code;
        if (code.contains('|')) {
           final parts = code.split('|');
           if (parts.length >= 2) {
             businessId = parts[0];
             productId = parts[1];
           }
        }

        if (businessId.isEmpty) {
           final user = context.read<AuthService>().currentUser;
           final empData = await context.read<DbService>().getPaymentDetails(user!.uid);
           businessId = empData?['businessId'] ?? '';
        }

        if (businessId.isNotEmpty) {
           await _checkProduct(businessId, productId);
        } else {
           throw Exception('Cannot determine Business ID');
        }
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.toString()}')));
      _resetState();
    }
  }

  Future<void> _verifyOrder(String orderId) async {
    final order = await context.read<DbService>().getOrder(orderId);
    if (order == null) throw Exception('Order not found');

    setState(() {
      _orderData = order;
      _isOrderVerified = order['status'] == 'VERIFIED';
      _isProcessing = false;
    });
  }

  Future<void> _confirmVerification() async {
    if (_orderData == null) return;
    try {
      final user = context.read<AuthService>().currentUser;
      final empId = user?.uid ?? 'Unknown';
      await context.read<DbService>().verifyOrder(_orderData!['orderId'], empId);
      
      if (!mounted) return;
      final orderId = _orderData!['orderId'];
      final bizName = _orderData!['businessName'] ?? 'Easy Shop';
      _resetState();

      Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => ExitApprovedScreen(
            orderId: orderId,
            storeName: bizName,
            employeeId: empId,
            timestamp: DateTime.now(),
          ),
        ),
      );
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Verification Failed: $e')));
    }
  }

  Future<void> _checkProduct(String businessId, String productId) async {
     final db = context.read<DbService>();
     final user = context.read<AuthService>().currentUser;
     final productDoc = await db.getProductDetails(businessId, productId);
     Map<String, dynamic> productInfo = {};
     
     if (productDoc != null && productDoc.data() != null) {
       productInfo = productDoc.data() as Map<String, dynamic>;
     }

     final sales = await db.findRecentOrdersWithProduct(businessId, productId);
     bool isDeleted = false;
     if (productInfo.isEmpty && sales.isNotEmpty) {
        final order = sales.first;
        final items = (order['items'] as List<dynamic>?) ?? [];
        final itemConfig = items.firstWhere((i) => i['productId'] == productId, orElse: () => null);
        if (itemConfig != null) {
           productInfo = {
             'productName': itemConfig['name'],
             'price': itemConfig['price'],
             'imageUrl': itemConfig['imageUrl'],
             'category': itemConfig['category'],
           };
           isDeleted = true;
        }
     }

     if (productInfo.isEmpty) throw Exception('Product data unavailable');

     setState(() {
       _scannedProduct = productInfo;
       _recentSales = sales;
       _isPaidMode = isDeleted;
       _isProcessing = false;
     });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          MobileScanner(
            controller: _controller,
            onDetect: _handleScan,
          ),
          _buildScannerOverlay(),
          _buildHeader(),
          if (_orderData != null || _scannedProduct != null || _isInvalidReceipt)
             _buildResultOverlay()
        ],
      ),
    );
  }

  Widget _buildScannerOverlay() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.5),
        border: Border.symmetric(
          vertical: BorderSide(color: Colors.white.withOpacity(0.1), width: 40),
          horizontal: BorderSide(color: Colors.black.withOpacity(0.2), width: 80),
        ),
      ),
      child: Center(
        child: Container(
          width: 250,
          height: 250,
          decoration: BoxDecoration(
            border: Border.all(color: Colors.white.withOpacity(0.5), width: 2),
            borderRadius: BorderRadius.circular(24),
          ),
          child: Stack(
            children: [
               _buildCorner(top: true, left: true),
               _buildCorner(top: true, right: true),
               _buildCorner(bottom: true, left: true),
               _buildCorner(bottom: true, right: true),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCorner({bool top = false, bool bottom = false, bool left = false, bool right = false}) {
    return Positioned(
      top: top ? 0 : null,
      bottom: bottom ? 0 : null,
      left: left ? 0 : null,
      right: right ? 0 : null,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(
          border: Border(
            top: top ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
            bottom: bottom ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
            left: left ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
            right: right ? const BorderSide(color: Colors.white, width: 4) : BorderSide.none,
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() {
    return Positioned(
      top: 0, left: 0, right: 0,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              IconButton(
                icon: const Icon(Icons.close_rounded, color: Colors.white, size: 28),
                onPressed: () => Navigator.pop(context),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(color: Colors.white.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                child: Text('AGENCY SCANNER', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 12)),
              ),
              IconButton(
                icon: const Icon(Icons.flashlight_on_rounded, color: Colors.white, size: 24),
                onPressed: () => _controller.toggleTorch(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildResultOverlay() {
    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return PremiumCard(
          borderRadius: 32,
          padding: EdgeInsets.zero,
          child: Column(
            children: [
               const SizedBox(height: 12),
               Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
               const SizedBox(height: 20),
               Expanded(
                 child: SingleChildScrollView(
                   controller: scrollController,
                   padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
                   child: _isInvalidReceipt 
                     ? _buildInvalidContent()
                   : (_orderData != null ? _buildOrderContent() : _buildProductContent()),
                 ),
               ),
               _buildFooterAction(),
            ],
          ),
        );
      },
    );
  }

  Widget _buildOrderContent() {
    final isVerified = _isOrderVerified;
    final items = (_orderData!['items'] as List<dynamic>?) ?? [];
    final total = _orderData!['amount'] ?? 0.0;

    return Column(
      children: [
        CircleAvatar(
          radius: 36,
          backgroundColor: (isVerified ? Colors.green : AppTheme.primary).withOpacity(0.1),
          child: Icon(isVerified ? Icons.verified_user_rounded : Icons.receipt_long_rounded, size: 40, color: isVerified ? Colors.green : AppTheme.primary),
        ),
        const SizedBox(height: 16),
        Text(isVerified ? 'ORDER VERIFIED' : 'PENDING EXIT', style: GoogleFonts.outfit(fontSize: 22, fontWeight: FontWeight.bold, letterSpacing: 0.5)),
        Text('Order ID: ${_orderData!['orderId'].toString().substring(0, 12).toUpperCase()}', style: TextStyle(color: Colors.grey[500], fontSize: 13)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider()),
        ...items.map((item) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            children: [
              Text('${item['quantity']}x', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, color: AppTheme.primary)),
              const SizedBox(width: 12),
              Expanded(child: Text(item['name'], style: const TextStyle(fontWeight: FontWeight.w500))),
              Text('₹${item['total']}', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
            ],
          ),
        )),
        const Divider(height: 32),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('TOTAL PAID', style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 11)),
            Text('₹${total.toStringAsFixed(2)}', style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.green[700])),
          ],
        ),
      ],
    );
  }

  Widget _buildProductContent() {
    return Column(
      children: [
        PremiumCard(
          color: _isPaidMode ? Colors.green.withOpacity(0.05) : Colors.orange.withOpacity(0.05),
          padding: const EdgeInsets.symmetric(vertical: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(_isPaidMode ? Icons.check_circle_rounded : Icons.warning_amber_rounded, color: _isPaidMode ? Colors.green : Colors.orange, size: 28),
              const SizedBox(width: 12),
              Text(
                _isPaidMode ? 'STATUS: PAID' : 'STATUS: UNVERIFIED',
                style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18, color: _isPaidMode ? Colors.green : Colors.orange),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        if (_scannedProduct!['imageUrl'] != null)
           ClipRRect(
             borderRadius: BorderRadius.circular(20),
             child: CachedNetworkImage(imageUrl: _scannedProduct!['imageUrl'], height: 180, width: double.infinity, fit: BoxFit.cover),
           ),
        const SizedBox(height: 20),
        Text(_scannedProduct!['productName'] ?? 'Unknown Item', style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold), textAlign: TextAlign.center),
        Text('MRP: ₹${_scannedProduct!['price']}', style: TextStyle(fontSize: 18, color: Colors.grey[600], fontWeight: FontWeight.w500)),
        const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Divider()),
        
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('MATCHING SALES', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, letterSpacing: 1, fontSize: 12)),
            Text('${_recentSales.length} Found', style: const TextStyle(color: Colors.grey, fontSize: 12)),
          ],
        ),
        const SizedBox(height: 12),
        ..._recentSales.map((sale) {
           final date = (sale['createdAt'] as Timestamp).toDate();
           return PremiumCard(
             margin: const EdgeInsets.only(bottom: 12),
             padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
             child: Row(
               children: [
                 const Icon(Icons.history_rounded, size: 20, color: Colors.grey),
                 const SizedBox(width: 12),
                 Text(DateFormat('hh:mm a').format(date), style: const TextStyle(fontWeight: FontWeight.w600)),
                 const Spacer(),
                 Text(sale['status'], style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: sale['status']=='VERIFIED' ? Colors.green : Colors.blue)),
               ],
             ),
           );
        }),
      ],
    );
  }

  Widget _buildInvalidContent() {
    return Column(
      children: [
        const CircleAvatar(radius: 40, backgroundColor: Colors.red, child: Icon(Icons.security_rounded, size: 48, color: Colors.white)),
        const SizedBox(height: 24),
        Text('SECURITY ALERT', style: GoogleFonts.outfit(fontSize: 26, fontWeight: FontWeight.bold, color: Colors.red)),
        const SizedBox(height: 12),
        Text(_errorMessage ?? 'Validation failure detected', textAlign: TextAlign.center, style: TextStyle(fontSize: 15, color: Colors.grey[700], height: 1.5)),
        const SizedBox(height: 32),
        const Text('Incident has been logged automatically. Please escort customer to manager.', textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 13, fontStyle: FontStyle.italic)),
      ],
    );
  }

  Widget _buildFooterAction() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05)),
      child: Column(
        children: [
          if (_orderData != null && !_isOrderVerified)
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _confirmVerification,
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green[700]),
                child: const Text('APPROVE EXIT'),
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            height: 50,
            child: TextButton(
              onPressed: _resetState,
              child: Text(_orderData != null || _scannedProduct != null ? 'SCAN NEXT' : 'DISMISS', style: GoogleFonts.outfit(fontWeight: FontWeight.bold, letterSpacing: 1)),
            ),
          ),
        ],
      ),
    );
  }
}
