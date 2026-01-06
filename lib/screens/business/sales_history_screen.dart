import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../services/db_service.dart';
import '../../services/auth_service.dart';
import '../../services/export_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_card.dart';

class SalesHistoryScreen extends StatefulWidget {
  const SalesHistoryScreen({super.key});

  @override
  State<SalesHistoryScreen> createState() => _SalesHistoryScreenState();
}

class _SalesHistoryScreenState extends State<SalesHistoryScreen> {
  String _filter = 'ALL'; // ALL, PAID, VERIFIED

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (user == null) return const Scaffold(body: Center(child: Text('Please login')));

    return Scaffold(
      appBar: AppBar(
        title: Text('Sales Analysis', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
      ),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
            child: Row(
              children: [
                _buildFilterChip('All Orders', 'ALL'),
                const SizedBox(width: 8),
                _buildFilterChip('Pending Verification', 'PAID'),
                const SizedBox(width: 8),
                _buildFilterChip('Verified', 'VERIFIED'),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<QuerySnapshot>(
              stream: context.read<DbService>().getBusinessOrders(user.uid),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.query_stats_rounded, size: 80, color: Colors.grey[isDark ? 800 : 200]),
                        const SizedBox(height: 20),
                        Text('No sales activity', style: GoogleFonts.outfit(color: Colors.grey[500])),
                      ],
                    ),
                  );
                }

                final docs = snapshot.data!.docs;
                final filteredDocs = docs.where((doc) {
                  if (_filter == 'ALL') return true;
                  final data = doc.data() as Map<String, dynamic>;
                  return data['status'] == _filter;
                }).toList();

                if (filteredDocs.isEmpty) {
                   return Center(child: Text('No $_filter transactions', style: GoogleFonts.outfit(color: Colors.grey[500])));
                }

                return ListView.builder(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  itemCount: filteredDocs.length,
                  itemBuilder: (context, index) {
                    final data = filteredDocs[index].data() as Map<String, dynamic>;
                    final status = data['status'] ?? 'UNKNOWN';
                    final date = (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now();
                    final items = (data['items'] as List<dynamic>?) ?? [];
                    final amount = data['amount'] ?? 0.0;
                    final orderId = data['orderId'] ?? 'Unknown';
                    final isVerified = status == 'VERIFIED';

                    return PremiumCard(
                      padding: EdgeInsets.zero,
                      child: ExpansionTile(
                        tilePadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
                        leading: CircleAvatar(
                          backgroundColor: (isVerified ? Colors.green : AppTheme.secondary).withOpacity(0.1),
                          child: Icon(
                            isVerified ? Icons.verified_user_rounded : Icons.pending_actions_rounded,
                            color: isVerified ? Colors.green : AppTheme.secondary,
                            size: 20,
                          ),
                        ),
                        title: Text(
                          '₹${amount.toStringAsFixed(2)}',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 18),
                        ),
                        subtitle: Text(
                          DateFormat('dd MMM • hh:mm a').format(date),
                          style: TextStyle(fontSize: 12, color: Colors.grey[500]),
                        ),
                        trailing: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: (isVerified ? Colors.green : AppTheme.secondary).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            status,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                              color: isVerified ? Colors.green[700] : AppTheme.secondary,
                            ),
                          ),
                        ),
                        children: [
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.02) : Colors.grey[50],
                              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(16)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text('Order ID: ', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                                    Text(orderId.toString().split('-').last, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  ],
                                ),
                                const SizedBox(height: 12),
                                ...items.map<Widget>((item) => Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 6),
                                  child: Row(
                                    children: [
                                      Text('${item['quantity']}x', style: TextStyle(color: AppTheme.secondary, fontWeight: FontWeight.bold, fontSize: 13)),
                                      const SizedBox(width: 12),
                                      Expanded(child: Text('${item['name']}', style: const TextStyle(fontSize: 14))),
                                      Text('₹${item['total']}', style: const TextStyle(fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                )).toList(),
                              ],
                            ),
                          )
                        ],
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
             final user = context.read<AuthService>().currentUser;
             if (user != null) {
               context.read<DbService>().getBusinessOrders(user.uid).first.then((snapshot) {
                  if (mounted) _showExportDialog(snapshot.docs);
               });
             }
        },
        label: const Text('EXPORT DATA', style: TextStyle(fontWeight: FontWeight.bold, letterSpacing: 1)),
        icon: const Icon(Icons.file_download_rounded),
        backgroundColor: Colors.green[600],
      ),
    );
  }

  Widget _buildFilterChip(String label, String value) {
    final isSelected = _filter == value;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return ChoiceChip(
      label: Text(label),
      selected: isSelected,
      onSelected: (_) => setState(() => _filter = value),
      selectedColor: AppTheme.primary,
      labelStyle: TextStyle(
        color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.black87),
        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
        fontSize: 13,
      ),
      backgroundColor: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    );
  }

  void _showExportDialog(List<QueryDocumentSnapshot> allDocs) {
    showDialog(
      context: context,
      builder: (context) => _ExportDialog(allDocs: allDocs),
    );
  }
}

class _ExportDialog extends StatefulWidget {
  final List<QueryDocumentSnapshot> allDocs;
  const _ExportDialog({required this.allDocs});

  @override
  State<_ExportDialog> createState() => _ExportDialogState();
}

class _ExportDialogState extends State<_ExportDialog> {
  DateTime? _startDate;
  DateTime? _endDate;
  String _selectedCategory = 'All';
  bool _isExporting = false;
  
  Set<String> _getAvailableCategories() {
    final Set<String> categories = {'All'};
    for (var doc in widget.allDocs) {
      final data = doc.data() as Map<String, dynamic>;
      final items = (data['items'] as List<dynamic>?) ?? [];
      for (var item in items) {
        if (item['category'] != null) {
          categories.add(item['category']);
        }
      }
    }
    return categories;
  }

  @override
  Widget build(BuildContext context) {
    final categories = _getAvailableCategories().toList();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return AlertDialog(
      title: Text('Export Report', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDateField('Start Date', _startDate, (d) => setState(() => _startDate = d)),
          const SizedBox(height: 12),
          _buildDateField('End Date', _endDate, (d) => setState(() => _endDate = d)),
          const SizedBox(height: 24),
          DropdownButtonFormField<String>(
            value: _selectedCategory,
            decoration: InputDecoration(
              labelText: 'Filter by Category',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            ),
            items: categories.map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (val) => setState(() => _selectedCategory = val!),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL')),
        ElevatedButton(
          style: ElevatedButton.styleFrom(backgroundColor: AppTheme.primary),
          onPressed: _isExporting ? null : () async {
             setState(() => _isExporting = true);
             try {
               await Provider.of<ExportService>(context, listen: false).generateAndShareExcel(
                 widget.allDocs, 
                 _startDate, 
                 _endDate, 
                 _selectedCategory
               );
               if (mounted) Navigator.pop(context);
             } catch (e) {
               ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Export Failed: $e'), behavior: SnackBarBehavior.floating));
             } finally {
               if (mounted) setState(() => _isExporting = false);
             }
          },
          child: _isExporting 
              ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)) 
              : const Text('DOWNLOAD'),
        )
      ],
    );
  }

  Widget _buildDateField(String label, DateTime? date, Function(DateTime) onSelect) {
    return InkWell(
      onTap: () async {
        final d = await showDatePicker(
          context: context, 
          initialDate: DateTime.now(), 
          firstDate: DateTime(2024), 
          lastDate: DateTime.now()
        );
        if (d != null) onSelect(d);
      },
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withOpacity(0.3)),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            const Icon(Icons.calendar_today_rounded, size: 18, color: AppTheme.primary),
            const SizedBox(width: 12),
            Text(date == null ? label : DateFormat('dd/MM/yyyy').format(date)),
          ],
        ),
      ),
    );
  }
}
