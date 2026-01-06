import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart'; // Added for StreamBuilder
import 'package:provider/provider.dart'; // Added for reading DbService
import '../../theme/app_theme.dart';
import 'customer_home_screen.dart';
import 'thank_you_screen.dart';
import '../../services/db_service.dart';

class PaymentSuccessScreen extends StatefulWidget {
  final String orderId;
  final String businessId;
  final double amount;
  final int itemCount;
  final List<Map<String, dynamic>>? items;

  const PaymentSuccessScreen({
    super.key,
    required this.orderId,
    required this.businessId,
    required this.amount,
    required this.itemCount,
    this.items,
  });

  @override
  State<PaymentSuccessScreen> createState() => _PaymentSuccessScreenState();
}

class _PaymentSuccessScreenState extends State<PaymentSuccessScreen> {
  @override
  Widget build(BuildContext context) {
    final qrData = 'ORDER|${widget.orderId}|${widget.businessId}';

    return WillPopScope(
      onWillPop: () async => false,
      child: Scaffold(
        backgroundColor: AppTheme.primary,
        body: StreamBuilder<DocumentSnapshot>(
          stream: context.read<DbService>().getOrderStream(widget.orderId),
          builder: (context, snapshot) {
             // Side Effect: Navigation
             if (snapshot.hasData && snapshot.data!.exists) {
               final data = snapshot.data!.data() as Map<String, dynamic>;
               if (data['status'] == 'VERIFIED') {
                 // Defer navigation to avoid build phase errors
                 WidgetsBinding.instance.addPostFrameCallback((_) {
                   if (mounted) {
                     Navigator.pushReplacement(
                       context,
                       MaterialPageRoute(builder: (_) => const ThankYouScreen()),
                     );
                   }
                 });
               }
             }

             return SafeArea(
              child: Column(
                children: [
                  const SizedBox(height: 40),
                  Text(
                    'Payment Successful!',
                    style: GoogleFonts.outfit(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  Text(
                    'Show this QR at the exit',
                    style: GoogleFonts.outfit(
                      color: Colors.white70,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 40),
                  // Ticket Card
                  Expanded(
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 24),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: Column(
                        children: [
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: Column(
                              children: [
                                Text(
                                  'ORDER #${widget.orderId}',
                                  style: GoogleFonts.outfit(
                                    color: Colors.grey,
                                    fontSize: 12,
                                    letterSpacing: 1,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${widget.amount.toStringAsFixed(2)}',
                                  style: GoogleFonts.outfit(
                                    fontSize: 36,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black,
                                  ),
                                ),
                                Text(
                                  '${widget.itemCount} Items',
                                  style: GoogleFonts.outfit(
                                    color: Colors.grey[600],
                                    fontSize: 14,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Divider(height: 1),
                          // QR Code Section
                          Expanded(
                            child: Center(
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  QrImageView(
                                    data: qrData,
                                    version: QrVersions.auto,
                                    size: 220,
                                  ),
                                  const SizedBox(height: 16),
                                  _buildStatusBadge(snapshot),
                                ],
                              ),
                            ),
                          ),
                          // Done Button
                          Padding(
                            padding: const EdgeInsets.all(24),
                            child: SizedBox(
                              width: double.infinity,
                              height: 50,
                              child: OutlinedButton(
                                onPressed: () {
                                  Navigator.pushAndRemoveUntil(
                                    context,
                                    MaterialPageRoute(builder: (_) => const CustomerHomeScreen()),
                                    (route) => false,
                                  );
                                },
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(color: AppTheme.primary),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                ),
                                child: Text(
                                  'DONE',
                                  style: GoogleFonts.outfit(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primary,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildStatusBadge(AsyncSnapshot<DocumentSnapshot> snapshot) {
     if (!snapshot.hasData) return const CircularProgressIndicator();
     
     final data = snapshot.data!.data() as Map<String, dynamic>?;
     final status = data?['status'] ?? 'PAID';
     
     Color color = Colors.orange;
     IconData icon = Icons.access_time_rounded;
     
     if (status == 'VERIFIED') {
       color = Colors.green;
       icon = Icons.check_circle_rounded;
     }

     return Container(
       padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
       decoration: BoxDecoration(
         color: color.withOpacity(0.1),
         borderRadius: BorderRadius.circular(20),
       ),
       child: Row(
         mainAxisSize: MainAxisSize.min,
         children: [
           Icon(icon, size: 16, color: color),
           const SizedBox(width: 8),
           Text(
             status,
             style: GoogleFonts.outfit(
               color: color,
               fontWeight: FontWeight.bold,
             ),
           ),
         ],
       ),
     );
  }
}
