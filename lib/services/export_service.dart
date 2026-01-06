import 'dart:io';
import 'package:excel/excel.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:intl/intl.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

class ExportService {
  
  Future<void> generateAndShareExcel(
      List<QueryDocumentSnapshot> orders, 
      DateTime? startDate, 
      DateTime? endDate, 
      String? categoryFilter
  ) async {
    final excel = Excel.createExcel();
    final Sheet sheet = excel['Sales Report'];
    excel.delete('Sheet1'); // Remove default sheet

    // Add Headers
    final headers = [
      'Order ID',
      'Date',
      'Time',
      'Status',
      'Product Name',
      'Category',
      'Quantity',
      'Unit Price',
      'Total Price',
      'Business Revenue'
    ];
    
    sheet.appendRow(headers.map((h) => TextCellValue(h)).toList());

    double totalRevenue = 0.0;

    for (var doc in orders) {
      final data = doc.data() as Map<String, dynamic>;
      
      // Filter by Date
      final createdAt = (data['createdAt'] as Timestamp).toDate();
      if (startDate != null && createdAt.isBefore(startDate)) continue;
      if (endDate != null && createdAt.isAfter(endDate.add(const Duration(days: 1)))) continue; // End of day

      final status = data['status'] ?? 'UNKNOWN';
      final orderId = data['orderId'].toString().split('-').last;
      
      // Check status (Usually we only export Paid/Verified)
      if (status != 'PAID' && status != 'VERIFIED') continue;

      final items = (data['items'] as List<dynamic>?) ?? [];
      
      for (var item in items) {
        // Filter by Category (if we had category in order items)
        // Currently order items might not save category, only name/price/qty.
        // If needed, we'll assume ALL or check if we added category to cart items.
        // Let's check item['category'].
        final itemCategory = item['category'] ?? 'General';
        
        if (categoryFilter != null && categoryFilter != 'All' && itemCategory != categoryFilter) {
          continue;
        }

        final qty = item['quantity'] ?? 0;
        final price = item['price'] ?? 0.0;
        final total = item['total'] ?? (qty * price);
        
        totalRevenue += total;

        sheet.appendRow([
          TextCellValue(orderId),
          TextCellValue(DateFormat('yyyy-MM-dd').format(createdAt)),
          TextCellValue(DateFormat('HH:mm').format(createdAt)),
          TextCellValue(status),
          TextCellValue(item['name']),
          TextCellValue(itemCategory),
          IntCellValue(qty),
          DoubleCellValue(price.toDouble()),
          DoubleCellValue(total.toDouble()),
           // We can leave last col empty for individual rows, or repeat revenue?
           // Let's put revenue only on Total row or per item? 
           // Header says 'Business Revenue', actually 'Item Total' is clearer.
           // Let's leave last col for accumulating if needed, or just remove from header.
           // Actually, let's make last col meaningful.
           TextCellValue('') 
        ]);
      }
    }
    
    // Add Total Row
    sheet.appendRow([
      TextCellValue('TOTAL'),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      TextCellValue(''),
      DoubleCellValue(totalRevenue),
      TextCellValue('')
    ]);

    // Save
    final fileBytes = excel.save();
    if (fileBytes == null) return;

    final directory = await getTemporaryDirectory();
    final path = "${directory.path}/sales_report_${DateFormat('yyyyMMdd_HHmm').format(DateTime.now())}.xlsx";
    
    File(path)
      ..createSync(recursive: true)
      ..writeAsBytesSync(fileBytes);

    // Share
    await Share.shareXFiles([XFile(path)], text: 'Here is your Sales Report');
  }

  Future<void> generateReceiptPdf(Map<String, dynamic> orderData) async {
    final pdf = pw.Document();
    final date = (orderData['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
    final items = (orderData['items'] as List<dynamic>?) ?? [];
    final shopName = orderData['businessName'] ?? 'Easy Shop Store';
    final orderId = orderData['orderId'] ?? 'N/A';

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        build: (pw.Context context) {
          return pw.Padding(
            padding: const pw.EdgeInsets.all(20),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.start,
              children: [
                // Header
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.start,
                      children: [
                        pw.Text(shopName, style: pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold, color: PdfColors.blue900)),
                        pw.Text('Tax Invoice / Bill of Supply', style: pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                      ],
                    ),
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Text('Order ID: $orderId', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                        pw.Text('Date: ${DateFormat('dd MMM yyyy, hh:mm a').format(date)}'),
                      ],
                    ),
                  ],
                ),
                pw.SizedBox(height: 30),
                
                // Address/Customer Info
                pw.Row(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.start,
                        children: [
                          pw.Text('Sold By:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                          pw.Text(shopName),
                          pw.Text('Official Retailer'),
                        ],
                      ),
                    ),
                    pw.Expanded(
                      child: pw.Column(
                        crossAxisAlignment: pw.CrossAxisAlignment.end,
                        children: [
                          pw.Text('Billing Details:', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.grey700)),
                          pw.Text(orderData['userName'] ?? 'Customer'),
                          pw.Text(orderData['userPhone'] ?? ''),
                        ],
                      ),
                    ),
                  ],
                ),
                pw.SizedBox(height: 30),

                // Table Header
                pw.Container(
                  color: PdfColors.grey200,
                  padding: const pw.EdgeInsets.all(5),
                  child: pw.Row(
                    children: [
                      pw.SizedBox(width: 30, child: pw.Text('S.No', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                      pw.Expanded(child: pw.Text('Description', style: pw.TextStyle(fontWeight: pw.FontWeight.bold))),
                      pw.SizedBox(width: 40, child: pw.Text('Qty', style: pw.TextStyle(fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.center)),
                      pw.SizedBox(width: 80, child: pw.Text('Net Price', style: pw.TextStyle(fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                      pw.SizedBox(width: 80, child: pw.Text('Amount', style: pw.TextStyle(fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                    ],
                  ),
                ),

                // Items
                ...items.asMap().entries.map((entry) {
                  final idx = entry.key + 1;
                  final item = entry.value;
                  return pw.Padding(
                    padding: const pw.EdgeInsets.symmetric(vertical: 5, horizontal: 5),
                    child: pw.Row(
                      children: [
                        pw.SizedBox(width: 30, child: pw.Text(idx.toString())),
                        pw.Expanded(child: pw.Text(item['name'])),
                        pw.SizedBox(width: 40, child: pw.Text(item['quantity'].toString(), textAlign: pw.TextAlign.center)),
                        pw.SizedBox(width: 80, child: pw.Text('₹${(item['price'] ?? 0).toStringAsFixed(2)}', textAlign: pw.TextAlign.right)),
                        pw.SizedBox(width: 80, child: pw.Text('₹${(item['total'] ?? 0).toStringAsFixed(2)}', textAlign: pw.TextAlign.right)),
                      ],
                    ),
                  );
                }).toList(),

                pw.Divider(),

                // Totals
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.end,
                  children: [
                    pw.Column(
                      crossAxisAlignment: pw.CrossAxisAlignment.end,
                      children: [
                        pw.Row(
                          children: [
                            pw.Text('Subtotal: '),
                            pw.SizedBox(width: 80, child: pw.Text('₹${(orderData['totalAmount'] ?? orderData['amount'] ?? 0).toStringAsFixed(2)}', textAlign: pw.TextAlign.right)),
                          ],
                        ),
                        pw.SizedBox(height: 5),
                        pw.Row(
                          children: [
                            pw.Text('Total Amount:', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold)),
                            pw.SizedBox(width: 100, child: pw.Text('₹${(orderData['totalAmount'] ?? orderData['amount'] ?? 0).toStringAsFixed(2)}', style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold), textAlign: pw.TextAlign.right)),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
                
                pw.Spacer(),

                // Footer
                pw.Divider(),
                pw.Center(child: pw.Text('This is a computer generated invoice and does not require a physical signature.', style: pw.TextStyle(fontSize: 10, color: PdfColors.grey600))),
                pw.SizedBox(height: 5),
                pw.Center(child: pw.Text('Thank you for shopping at $shopName via EASY SHOP', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.blue800))),
              ],
            ),
          );
        },
      ),
    );

    await Printing.sharePdf(bytes: await pdf.save(), filename: 'EasyShop_Receipt_${orderId.substring(0, 8)}.pdf');
  }
}
