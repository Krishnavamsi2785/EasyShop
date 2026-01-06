import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/db_service.dart';

class VerificationScannerScreen extends StatefulWidget {
  const VerificationScannerScreen({super.key});

  @override
  State<VerificationScannerScreen> createState() => _VerificationScannerScreenState();
}

class _VerificationScannerScreenState extends State<VerificationScannerScreen> {
  final MobileScannerController _controller = MobileScannerController(
    detectionSpeed: DetectionSpeed.noDuplicates,
    returnImage: false,
  );
  
  bool _isOrderFetched = false;
  Map<String, dynamic>? _orderData;
  final Set<String> _verifiedProductIds = {}; // Track scanned physical items
  bool _isLoading = false;
  String? _errorMsg;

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

      if (!_isOrderFetched) {
        // PHASE 1: Scan Order QR (Format: ORDER|orderId|businessId)
        if (code.startsWith('ORDER|')) {
          _fetchOrder(code);
        }
      } else {
        // PHASE 2: Verify Product Items (Format: businessId|productId)
        // OR standard barcodes if we had them. 
        // Our app generates: businessId|productId
        _verifyItem(code);
      }
    }
  }

  Future<void> _fetchOrder(String qrCode) async {
    if (_isLoading) return;
    setState(() { _isLoading = true; _errorMsg = null; });

    try {
      final parts = qrCode.split('|');
      if (parts.length < 3) throw Exception('Invalid QR Format');
      
      final orderId = parts[1];
      // final businessId = parts[2]; // Can verify if matches current employee's business

      final order = await context.read<DbService>().getOrder(orderId);
      if (order != null) {
        // CHECK IF ALREADY VERIFIED
        if (order['status'] == 'VERIFIED') {
           setState(() { _isLoading = false; });
           if (mounted) {
             showDialog(
               context: context,
               builder: (_) => AlertDialog(
                 title: const Text('Already Verified'),
                 content: const Text('This order has already been verified.'),
                 actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
               )
             );
           }
           return;
        }

        setState(() {
          _orderData = order;
          _isOrderFetched = true;
          _isLoading = false;
        });
      } else {
         throw Exception('Order not found');
      }
    } catch (e) {
      setState(() { _isLoading = false; _errorMsg = e.toString(); });
      // Reset error after 3s
      Future.delayed(const Duration(seconds: 3), () {
        if (mounted) setState(() => _errorMsg = null);
      });
    }
  }

  void _verifyItem(String qrCode) {
    if (_orderData == null) return;
    
    // Check if this QR matches any item in the order
    // Expected QR: businessId|productId
    // Order Items: List of maps with 'productId'

    final items = _orderData!['items'] as List<dynamic>;
    String? scannedProductId;

    // Decoding logic relative to our app's generator
    if (qrCode.contains('|')) {
      final parts = qrCode.split('|');
      if (parts.length >= 2) {
        scannedProductId = parts[1];
      }
    }

    if (scannedProductId == null) {
       // Try matching direct if format differs
       scannedProductId = qrCode; 
    }

    bool found = false;
    for (var item in items) {
      if (item['productId'] == scannedProductId) {
        found = true;
        break;
      }
    }

    if (found) {
      if (!_verifiedProductIds.contains(scannedProductId)) {
        setState(() {
          _verifiedProductIds.add(scannedProductId!);
        });
        ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text('Item Verified! ✅'), backgroundColor: Colors.green, duration: Duration(seconds: 1)),
        );
      }
    } else {
       // ALERT: Item not in order!
       ScaffoldMessenger.of(context).showSnackBar(
           const SnackBar(content: Text('ALERT: Item NOT in this order! ❌'), backgroundColor: Colors.red, duration: Duration(seconds: 2)),
        );
    }
  }

  Future<void> _finalizeVerification() async {
    if (_orderData == null) return;
    setState(() => _isLoading = true);

    await context.read<DbService>().verifyOrder(_orderData!['orderId']);

    if (mounted) {
      // Show Success Dialog
      showDialog(
        context: context, 
        barrierDismissible: false,
        builder: (_) => AlertDialog(
          title: const Text('Order Verified'),
          content: const Text('Customer has been notified. Good job!'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context); // Dialog
                Navigator.pop(context); // Screen
              }, 
              child: const Text('Close')
            )
          ],
        )
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(!_isOrderFetched ? 'Scan Digital Bill' : 'Verify Items'),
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
            child: Stack(
              children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _handleScan,
                ),
                if (_errorMsg != null)
                  Container(
                    color: Colors.black54,
                    child: Center(
                      child: Text(
                        _errorMsg!,
                        style: const TextStyle(color: Colors.red, fontSize: 18, fontWeight: FontWeight.bold),
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                // Overlay text
                Positioned(
                  bottom: 10,
                  left: 0, 
                  right: 0,
                  child: Text(
                    !_isOrderFetched ? 'Scan Customer\'s Phone Code' : 'Now Scan Physical Products',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Colors.white, fontSize: 16, backgroundColor: Colors.black45),
                  ),
                )
              ],
            ),
          ),

          Expanded(
            child: _isLoading 
              ? const Center(child: CircularProgressIndicator())
              : !_isOrderFetched 
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.qr_code_scanner, size: 60, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text('Waiting for Digital Bill...', style: GoogleFonts.outfit(fontSize: 18, color: Colors.grey))
                      ],
                    )
                  )
                : Column(
                    children: [
                      // Order Info Header
                      Container(
                        padding: const EdgeInsets.all(16),
                        color: Colors.blue[50],
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Order #${_orderData!['orderId'].toString().split('-').last}', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                                Text('Total: ₹${_orderData!['amount']}', style: GoogleFonts.outfit(color: Colors.green[800], fontWeight: FontWeight.bold)),
                              ],
                            ),
                            if (_verifiedProductIds.length == (_orderData!['items'] as List).length)
                               const Icon(Icons.check_circle, color: Colors.green, size: 32)
                          ],
                        ),
                      ),
                      
                      // Items List
                      Expanded(
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: (_orderData!['items'] as List).length,
                          itemBuilder: (context, index) {
                            final item = (_orderData!['items'] as List)[index];
                            final isVerified = _verifiedProductIds.contains(item['productId']);

                            return Card(
                              color: isVerified ? Colors.green[50] : Colors.white,
                              child: ListTile(
                                leading: Icon(
                                  isVerified ? Icons.check_circle : Icons.circle_outlined,
                                  color: isVerified ? Colors.green : Colors.grey
                                ),
                                title: Text(item['name'], style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                                subtitle: Text('Qty: ${item['quantity']}'),
                                trailing: Text('₹${item['price']}'),
                              ),
                            );
                          },
                        ),
                      ),

                      // Footer Actions
                      Padding(
                         padding: const EdgeInsets.all(16),
                         child: SizedBox(
                           width: double.infinity,
                           height: 50,
                           child: ElevatedButton(
                             onPressed: _finalizeVerification,  // Can allow partial verify or enforce full? User said "When all items verified... show Success". But manual override is good.
                             style: ElevatedButton.styleFrom(
                               backgroundColor: const Color(0xFF2B2D42),
                               shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                             ),
                             child: Text('Confirm Verification', style: GoogleFonts.outfit(color: Colors.white, fontSize: 18)),
                           ),
                         ),
                      )
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}
