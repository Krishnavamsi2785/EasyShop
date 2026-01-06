import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/auth_service.dart';
import '../../services/db_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_card.dart';
import 'add_product_screen.dart';
import 'employee_management_screen.dart';
import 'payment_settings_screen.dart';
import 'sales_history_screen.dart';
import 'business_profile_screen.dart';

class BusinessHomeScreen extends StatefulWidget {
  const BusinessHomeScreen({super.key});

  @override
  State<BusinessHomeScreen> createState() => _BusinessHomeScreenState();
}

class _BusinessHomeScreenState extends State<BusinessHomeScreen> {
  final Set<String> _selectedProductIds = {};
  bool _isSelectionMode = false;

  void _toggleSelection(String id) {
    setState(() {
      if (_selectedProductIds.contains(id)) {
        _selectedProductIds.remove(id);
      } else {
        _selectedProductIds.add(id);
      }
      _isSelectionMode = _selectedProductIds.isNotEmpty;
    });
  }

  void _clearSelection() {
    setState(() {
      _selectedProductIds.clear();
      _isSelectionMode = false;
    });
  }

  Future<void> _deleteSelected() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Products?'),
        content: Text('Are you sure you want to delete ${_selectedProductIds.length} products?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );

    if (confirmed == true) {
      final user = context.read<AuthService>().currentUser;
      if (user != null) {
        await context.read<DbService>().deleteProducts(user.uid, _selectedProductIds.toList());
        _clearSelection();
      }
    }
  }

  Future<void> _handleDownloadQrs(List<Map<String, dynamic>> products) async {
    final pdf = pw.Document();

    final chunks = <List<Map<String, dynamic>>>[];
    for (var i = 0; i < products.length; i += 12) {
      chunks.add(products.sublist(i, i + 12 > products.length ? products.length : i + 12));
    }

    for (var chunk in chunks) {
      pdf.addPage(
        pw.Page(
          build: (pw.Context context) {
            return pw.GridView(
              crossAxisCount: 3,
              childAspectRatio: 0.8,
              children: chunk.map((p) {
                final qrData = '${p['businessId']}|${p['id']}';
                return pw.Column(
                  mainAxisAlignment: pw.MainAxisAlignment.center,
                  children: [
                    pw.BarcodeWidget(
                      barcode: pw.Barcode.qrCode(),
                      data: qrData,
                      width: 100,
                      height: 100,
                    ),
                    pw.SizedBox(height: 5),
                    pw.Text(
                      p['productName'],
                      style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold),
                      textAlign: pw.TextAlign.center,
                    ),
                    pw.Text(
                      'Price: ${p['price']}',
                      style: const pw.TextStyle(fontSize: 8),
                    ),
                  ],
                );
              }).toList(),
            );
          },
        ),
      );
    }

    await Printing.layoutPdf(
      onLayout: (PdfPageFormat format) async => pdf.save(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    
    final hasSelection = _selectedProductIds.isNotEmpty;

    return Scaffold(
      appBar: AppBar(
        title: Text(
           hasSelection ? '${_selectedProductIds.length} Selected' : 'Inventory',
           style: GoogleFonts.outfit(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (hasSelection) ...[
             IconButton(
              icon: const Icon(Icons.delete_outline, color: Colors.red),
              onPressed: _deleteSelected,
              tooltip: 'Delete Selected',
            ),
            IconButton(
              icon: Icon(Icons.download_rounded, color: isDark ? Colors.white70 : AppTheme.primary),
              onPressed: () async {
                 final snapshot = await context.read<DbService>().getBusinessProducts(user.uid).first;
                 final products = snapshot.docs.where((doc) => _selectedProductIds.contains(doc.id)).map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    return {...data, 'id': doc.id, 'businessId': user.uid};
                 }).toList();
                 if (products.isNotEmpty) {
                   _handleDownloadQrs(products);
                 }
              },
              tooltip: 'Download QRs', 
            ),
            IconButton(
              icon: const Icon(Icons.close),
              onPressed: _clearSelection,
            ),
          ] else ...[
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProductScreen())),
              tooltip: 'Add Product',
            ),
            PopupMenuButton<String>(
              onSelected: (val) {
                switch(val) {
                  case 'staff': Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeManagementScreen())); break;
                  case 'payment': Navigator.push(context, MaterialPageRoute(builder: (_) => const PaymentSettingsScreen())); break;
                  case 'sales': Navigator.push(context, MaterialPageRoute(builder: (_) => const SalesHistoryScreen())); break;
                  case 'profile': Navigator.push(context, MaterialPageRoute(builder: (_) => const BusinessProfileScreen())); break;
                }
              },
              itemBuilder: (context) => [
                const PopupMenuItem(value: 'sales', child: ListTile(leading: Icon(Icons.insights_rounded), title: Text('Sales Analysis'))),
                const PopupMenuItem(value: 'staff', child: ListTile(leading: Icon(Icons.people_outline), title: Text('Staff Management'))),
                const PopupMenuItem(value: 'payment', child: ListTile(leading: Icon(Icons.payment_rounded), title: Text('Payment Settings'))),
                const PopupMenuItem(value: 'profile', child: ListTile(leading: Icon(Icons.account_circle_outlined), title: Text('Store Profile'))),
              ],
              icon: const Icon(Icons.more_vert),
            ),
            const SizedBox(width: 8),
          ],
        ],
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: context.read<DbService>().getBusinessProducts(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(40.0),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.inventory_2_outlined, size: 80, color: Colors.grey[isDark ? 800 : 200]),
                    const SizedBox(height: 24),
                    Text(
                      'No products yet',
                      style: GoogleFonts.outfit(fontSize: 20, fontWeight: FontWeight.bold, color: Colors.grey[500]),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Start by adding your first product to generate QR codes and start selling.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey[400]),
                    ),
                    const SizedBox(height: 32),
                    ElevatedButton.icon(
                      onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProductScreen())),
                      icon: const Icon(Icons.add),
                      label: const Text('Add First Product'),
                    ),
                  ],
                ),
              ),
            );
          }

          final docs = snapshot.data!.docs;
          final Map<String, List<Map<String, dynamic>>> groupedProducts = {};
          
          for (var doc in docs) {
            final data = doc.data() as Map<String, dynamic>;
            final product = {...data, 'id': doc.id, 'businessId': user.uid};
            final category = (product['category'] as String?)?.isNotEmpty == true 
                ? product['category'] as String 
                : 'General';
            
            if (!groupedProducts.containsKey(category)) groupedProducts[category] = [];
            groupedProducts[category]!.add(product);
          }

          final sortedKeys = groupedProducts.keys.toList()..sort((a, b) {
            if (a == 'General') return -1;
            if (b == 'General') return 1;
            return a.compareTo(b);
          });

          final List<dynamic> flatList = [];
          for (var category in sortedKeys) {
            flatList.add(category);
            flatList.addAll(groupedProducts[category]!);
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            itemCount: flatList.length,
            itemBuilder: (context, index) {
              final item = flatList[index];

              if (item is String) {
                return Padding(
                  padding: const EdgeInsets.only(top: 24, bottom: 12, left: 8),
                  child: Row(
                    children: [
                      Container(width: 4, height: 18, decoration: BoxDecoration(color: AppTheme.primary, borderRadius: BorderRadius.circular(2))),
                      const SizedBox(width: 10),
                      Text(
                        item.toUpperCase(),
                        style: GoogleFonts.outfit(
                          fontSize: 13, 
                          fontWeight: FontWeight.bold,
                          letterSpacing: 1.2,
                          color: Colors.grey[600]
                        ),
                      ),
                    ],
                  ),
                );
              }

              final product = item as Map<String, dynamic>;
              final qrData = '${product['businessId']}|${product['id']}';
              final isSelected = _selectedProductIds.contains(product['id']);

              return PremiumCard(
                onTap: () => _toggleSelection(product['id']),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                borderRadius: 16,
                boxShadow: isSelected ? [BoxShadow(color: AppTheme.primary.withOpacity(0.2), blurRadius: 10, offset: const Offset(0, 4))] : null,
                color: isSelected ? (isDark ? AppTheme.primary : const Color(0xFFF0F2F5)) : null,
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.withOpacity(0.1)),
                      ),
                      child: product['imageUrl'] != null && product['imageUrl'].toString().isNotEmpty
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: CachedNetworkImage(
                              imageUrl: product['imageUrl'],
                              fit: BoxFit.cover,
                            ),
                          )
                        : Padding(
                            padding: const EdgeInsets.all(4),
                            child: QrImageView(data: qrData, size: 56, gapless: false),
                          ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product['productName'],
                            style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                '₹${product['price']}',
                                style: const TextStyle(color: Colors.green, fontWeight: FontWeight.bold),
                              ),
                              if (product['productNumber'] != null) ...[
                                const SizedBox(width: 8),
                                Text(
                                  '• ${product['productNumber']}',
                                  style: TextStyle(color: Colors.grey[500], fontSize: 12),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                    Checkbox(
                      value: isSelected,
                      onChanged: (v) => _toggleSelection(product['id']),
                      activeColor: AppTheme.primary,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(6)),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
      floatingActionButton: hasSelection ? null : FloatingActionButton(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddProductScreen())),
        backgroundColor: AppTheme.secondary,
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
      ),
    );
  }
}
// ignore_for_file: unused_element
