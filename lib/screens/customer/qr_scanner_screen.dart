import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:provider/provider.dart';
import '../../services/db_service.dart';
import '../../services/cart_service.dart';
import '../../theme/app_theme.dart';
import 'checkout_screen.dart';

class QrScannerScreen extends StatefulWidget {
  const QrScannerScreen({super.key});

  @override
  State<QrScannerScreen> createState() => _QrScannerScreenState();
}

class _QrScannerScreenState extends State<QrScannerScreen> {
  final MobileScannerController cameraController = MobileScannerController();
  
  bool _isProcessing = false;
  int? _feedbackStatus; // 1 = Success, 2 = Error
  String? _feedbackMessage;
  
  @override
  void dispose() {
    cameraController.dispose();
    super.dispose();
  }

  Future<void> _handleScan(String rawValue) async {
    if (_isProcessing || !mounted) return;

    setState(() => _isProcessing = true);
    
    // 1. Debounce: Stop camera to prevent rapid-fire scans
    // We don't fully stop() because restarting is slow, instead we just lock _isProcessing
    // But for better UX, let's pause momentarily if needed, or just rely on the feedback overlay
    
    try {
      final parts = rawValue.split('|');
      if (parts.length != 2) throw Exception('Invalid QR Format');

      final businessId = parts[0];
      final productId = parts[1];

      final db = context.read<DbService>();
      final cart = context.read<CartService>();

      // 2. Business Logic Validation
      if (cart.currentBusinessId != null && cart.currentBusinessId != businessId) {
        throw Exception('Finish checkout at ${cart.currentBusinessName} first!');
      }

      // 3. Fetch Product
      final snapshot = await db.getProductDetails(businessId, productId);
      
      if (snapshot != null && snapshot.exists && snapshot.data() != null) {
        final data = snapshot.data() as Map<String, dynamic>;
        
        // 4. Fetch Business Name (Lazy Load)
        String? businessName = cart.currentBusinessName;
        if (businessName == null) {
          final bizDoc = await db.getBusinessDetails(businessId);
          businessName = bizDoc?['businessName'];
        }

        // 5. Add to Cart
        cart.addItem(
          productId: productId,
          businessId: businessId,
          businessName: businessName,
          name: data['productName'] ?? 'Unknown',
          price: (data['price'] ?? 0).toDouble(),
          discount: (data['discount'] ?? 0).toDouble(),
          imageUrl: data['imageUrl'],
          category: data['category'],
        );

        // 6. Success Feedback
        setState(() {
          _feedbackStatus = 1;
          _feedbackMessage = '${data['productName']} Added!';
        });

      } else {
        throw Exception('Product Not Found');
      }

    } catch (e) {
      setState(() {
        _feedbackStatus = 2;
        _feedbackMessage = e.toString().replaceAll('Exception: ', '');
      });
    }

    // 7. Reset Loop
    await Future.delayed(const Duration(seconds: 2));
    if (mounted) {
      setState(() {
        _feedbackStatus = null;
        _isProcessing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.black54,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text('Scan Product QR', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.flash_on, color: Colors.white),
            onPressed: () => cameraController.toggleTorch(),
          ),
          TextButton(
            onPressed: () async {
              await cameraController.stop();
              if (context.mounted) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
              }
            },
            child: Text('Done', style: GoogleFonts.outfit(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
      body: Stack(
        children: [
          // 1. Camera Layer
          Positioned.fill(
            child: MobileScanner(
              controller: cameraController,
              fit: BoxFit.cover,
              onDetect: (capture) {
                final barcode = capture.barcodes.firstOrNull;
                if (barcode?.rawValue != null) {
                  _handleScan(barcode!.rawValue!);
                }
              },
            ),
          ),

          // 2. Scanner Guideline Overlay
          Center(
             child: Container(
               width: 250,
               height: 250,
               decoration: BoxDecoration(
                 border: Border.all(color: Colors.white.withOpacity(0.5), width: 2),
                 borderRadius: BorderRadius.circular(20),
               ),
               child: Column(
                 mainAxisAlignment: MainAxisAlignment.spaceBetween,
                 children: [
                   Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      _corner(0), _corner(1)
                   ]),
                   Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                      _corner(3), _corner(2)
                   ]),
                 ],
               ),
             ),
          ),

          // 3. Feedback Overlay
          if (_feedbackStatus != null)
            Container(
              color: Colors.black54,
              child: Center(
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 40),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        _feedbackStatus == 1 ? Icons.check_circle_rounded : Icons.error_rounded,
                        color: _feedbackStatus == 1 ? Colors.green : Colors.red,
                        size: 64,
                      ),
                      const SizedBox(height: 16),
                      Text(
                        _feedbackMessage ?? '',
                        textAlign: TextAlign.center,
                        style: GoogleFonts.outfit(
                          fontSize: 18, 
                          fontWeight: FontWeight.bold,
                          color: _feedbackStatus == 1 ? Colors.green[800] : Colors.red[800],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            
          // 4. Cart Overlay (Bottom Sheet)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Consumer<CartService>(
              builder: (context, cart, _) {
                if (cart.isEmpty) {
                   return Container(
                     padding: const EdgeInsets.all(24),
                     decoration: const BoxDecoration(
                       gradient: LinearGradient(
                         begin: Alignment.topCenter,
                         end: Alignment.bottomCenter,
                         colors: [Colors.transparent, Colors.black54],
                       ),
                     ),
                     child: Text(
                       'Align QR code within the frame',
                       textAlign: TextAlign.center,
                       style: GoogleFonts.outfit(color: Colors.white70),
                     ),
                   );
                }
                
                return Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(color: Colors.black.withOpacity(0.2), blurRadius: 20),
                    ],
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: AppTheme.primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '${cart.itemCount}',
                              style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: AppTheme.primary),
                            ),
                            Text(
                              'Items',
                              style: GoogleFonts.outfit(fontSize: 10, color: AppTheme.primary),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Total',
                              style: GoogleFonts.outfit(color: Colors.grey[600], fontSize: 12),
                            ),
                            Text(
                              '₹${cart.totalAmount.toStringAsFixed(0)}',
                              style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: Colors.black),
                            ),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () async {
                           await cameraController.stop();
                           if (context.mounted) {
                             Navigator.push(context, MaterialPageRoute(builder: (_) => const CheckoutScreen()));
                           }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primary,
                          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: Row(
                          children: [
                            const Text('Checkout'),
                            const SizedBox(width: 8),
                            const Icon(Icons.arrow_forward_rounded, size: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Widget _corner(int rotation) {
    return RotatedBox(
      quarterTurns: rotation,
      child: Container(
        width: 20,
        height: 20,
        decoration: const BoxDecoration(
          border: Border(
            left: BorderSide(color: Colors.white, width: 4),
            top: BorderSide(color: Colors.white, width: 4),
          ),
        ),
      ),
    );
  }
}
