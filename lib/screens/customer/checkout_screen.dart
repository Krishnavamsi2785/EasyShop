import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../../services/cart_service.dart';
import '../../services/db_service.dart';
import '../../services/auth_service.dart' as auth_service; // Alias to avoid conflict
import '../../theme/app_theme.dart';
import 'payment_success_screen.dart';

class CheckoutScreen extends StatefulWidget {
  const CheckoutScreen({super.key});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  late Razorpay _razorpay;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _razorpay = Razorpay();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _handlePaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _handlePaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _handleExternalWallet);
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  Future<void> _handlePayment() async {
    final cart = context.read<CartService>();
    if (cart.isEmpty) return;

    final amountInPaise = (cart.totalAmount * 100).toInt();

    // SENSITIVE: In production, fetch this from backend
    // For MVP/Test, we use the test key provided in logs or context
    var options = {
      'key': 'rzp_test_RjuEdjSYdQBAHl', // Test Key
      'amount': amountInPaise,
      'name': cart.currentBusinessName ?? 'EasyShop Store',
      'description': 'Payment for ${cart.itemCount} items',
      'currency': 'INR',
      'prefill': {
        'contact': '', // Can be pre-filled from user profile
        'email': context.read<auth_service.AuthService>().currentUser?.email ?? '',
      },
      'theme': {
        'color': '#EF233C' // AppTheme.secondary hex
      }
    };

    try {
      _razorpay.open(options);
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Razorpay Error: $e')),
      );
    }
  }

  void _handlePaymentError(PaymentFailureResponse response) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Payment Failed: ${response.message}')),
    );
  }

  void _handleExternalWallet(ExternalWalletResponse response) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('External Wallet Selected: ${response.walletName}')),
    );
  }

  Future<void> _handlePaymentSuccess(PaymentSuccessResponse response) async {
    if (!mounted) return;
    setState(() => _isLoading = true);

    try {
      final cart = context.read<CartService>();
      final db = context.read<DbService>();
      final auth = context.read<auth_service.AuthService>();

      final orderId = 'ORD-${DateTime.now().millisecondsSinceEpoch}';
      final businessId = cart.currentBusinessId!;
      final user = auth.currentUser!;
      
      // Prepare Items Data
      final itemsList = cart.items.values.map((item) => {
        'productId': item.productId,
        'name': item.name,
        'quantity': item.quantity,
        'price': item.price,
        'total': item.total,
        'imageUrl': item.imageUrl,
      }).toList();

      // Create Order in Firestore
      await db.saveOrder(orderId, {
        'orderId': orderId,
        'businessId': businessId,
        'businessName': cart.currentBusinessName,
        'userId': user.uid,
        'userEmail': user.email,
        'amount': cart.totalAmount,
        'itemCount': cart.itemCount,
        'items': itemsList,
        'paymentId': response.paymentId,
        'signature': response.signature, // DO NOT store signature in plain text in production!
        'status': 'PAID',
        'createdAt': FieldValue.serverTimestamp(),
      });

      // Update Inventory: Remove sold items
      for (var item in cart.items.values) {
        await db.deleteProduct(businessId, item.productId);
      }
      
      // Clear Cart
      final paidAmount = cart.totalAmount;
      final paidItems = cart.itemCount;
      cart.clear();

      setState(() => _isLoading = false);

      if (!mounted) return;
      
      // Navigate to Success Screen
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentSuccessScreen(
            orderId: orderId,
            businessId: businessId,
            amount: paidAmount,
            itemCount: paidItems,
          ),
        ),
      );

    } catch (e) {
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Order Creation Failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<CartService>(
      builder: (context, cart, _) {
        return Scaffold(
          backgroundColor: Colors.grey[50],
          appBar: AppBar(
            title: Text('Checkout', style: GoogleFonts.outfit(color: Colors.black, fontWeight: FontWeight.bold)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            iconTheme: const IconThemeData(color: Colors.black),
          ),
          body: _isLoading 
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: ListView.separated(
                      padding: const EdgeInsets.all(24),
                      itemCount: cart.items.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        final item = cart.items.values.elementAt(index);
                        return _buildCartItem(cart, item);
                      },
                    ),
                  ),
                  _buildBottomBar(cart),
                ],
              ),
        );
      },
    );
  }

  Widget _buildCartItem(CartService cart, CartItem item) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10),
        ],
      ),
      child: Row(
        children: [
          // Image / Icon
          Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(12),
              image: item.imageUrl != null 
                ? DecorationImage(image: NetworkImage(item.imageUrl!), fit: BoxFit.cover)
                : null,
            ),
            child: item.imageUrl == null ? Icon(Icons.shopping_bag_outlined, color: Colors.grey[400]) : null,
          ),
          const SizedBox(width: 16),
          // Details
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.name, style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16)),
                Text('₹${item.price.toStringAsFixed(0)}', style: GoogleFonts.outfit(color: Colors.grey[600], fontSize: 13)),
              ],
            ),
          ),
          // Controls
          Column(
            children: [
               IconButton(
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => cart.removeItem(item.productId),
              ),
              Row(
                children: [
                  IconButton(
                    icon: const Icon(Icons.remove_circle_outline),
                    color: Colors.grey,
                    onPressed: () => cart.removeSingleItem(item.productId),
                  ),
                  Text('${item.quantity}', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
                  IconButton(
                    icon: const Icon(Icons.add_circle_outline),
                    color: AppTheme.primary,
                    onPressed: () => cart.addItem(
                      productId: item.productId, 
                      businessId: item.businessId, 
                      name: item.name, 
                      price: item.price
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildBottomBar(CartService cart) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        boxShadow: [
          BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 20, offset: const Offset(0, -5)),
        ],
      ),
      child: SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Total Amount', style: GoogleFonts.outfit(color: Colors.grey[600], fontSize: 16)),
                Text('₹${cart.totalAmount.toStringAsFixed(2)}', style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold)),
              ],
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _handlePayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.secondary,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  elevation: 4,
                ),
                child: Text('PAY NOW', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.white)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
