import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../services/auth_service.dart';
import '../../services/db_service.dart';
import '../../services/export_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_card.dart';
import '../../widgets/custom_text_field.dart';
import '../welcome_screen.dart';

class BusinessProfileScreen extends StatefulWidget {
  const BusinessProfileScreen({super.key});

  @override
  State<BusinessProfileScreen> createState() => _BusinessProfileScreenState();
}

class _BusinessProfileScreenState extends State<BusinessProfileScreen> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _formKey = GlobalKey<FormState>();
  
  late TextEditingController _businessNameController;
  late TextEditingController _ownerNameController;
  late TextEditingController _categoryController;
  late TextEditingController _addressController;
  late TextEditingController _phoneController;
  late TextEditingController _emailController;

  bool _isLoading = false;
  bool _isSaving = false;
  Map<String, dynamic>? _businessData;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    _businessNameController = TextEditingController();
    _ownerNameController = TextEditingController();
    _categoryController = TextEditingController();
    _addressController = TextEditingController();
    _phoneController = TextEditingController();
    _emailController = TextEditingController();
    _fetchBusinessData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _businessNameController.dispose();
    _ownerNameController.dispose();
    _categoryController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  Future<void> _fetchBusinessData() async {
    setState(() => _isLoading = true);
    final user = context.read<AuthService>().currentUser;
    if (user != null) {
      final data = await context.read<DbService>().getBusinessDetails(user.uid);
      if (mounted && data != null) {
        setState(() {
          _businessData = data;
          _businessNameController.text = data['businessName'] ?? '';
          _ownerNameController.text = data['ownerName'] ?? '';
          _categoryController.text = data['category'] ?? '';
          _addressController.text = data['address'] ?? '';
          _phoneController.text = data['phone'] ?? '';
          _emailController.text = data['email'] ?? user.email ?? '';
          _isLoading = false;
        });
      }
    }
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    final user = context.read<AuthService>().currentUser;
    if (user != null) {
      final updatedData = {
        'businessName': _businessNameController.text.trim(),
        'ownerName': _ownerNameController.text.trim(),
        'category': _categoryController.text.trim(),
        'address': _addressController.text.trim(),
        'phone': _phoneController.text.trim(),
        'email': _emailController.text.trim(),
      };
      await context.read<DbService>().updateBusinessDetails(user.uid, updatedData);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully'), behavior: SnackBarBehavior.floating),
        );
        setState(() => _isSaving = false);
      }
    }
  }

  Future<void> _toggleSetting(String key, dynamic value) async {
    final user = context.read<AuthService>().currentUser;
    if (user != null) {
      await context.read<DbService>().updateBusinessSettings(user.uid, {key: value});
      _fetchBusinessData();
    }
  }

  Future<void> _signOut() async {
    await context.read<AuthService>().signOut();
    if (mounted) {
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const WelcomeScreen()),
        (route) => false,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Business Settings', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          labelColor: AppTheme.primary,
          unselectedLabelColor: Colors.grey,
          indicatorColor: AppTheme.primary,
          indicatorWeight: 3,
          labelStyle: GoogleFonts.outfit(fontWeight: FontWeight.bold, fontSize: 13),
          tabs: const [
            Tab(text: 'PROFILE'),
            Tab(text: 'OPERATIONS'),
            Tab(text: 'INSIGHTS'),
            Tab(text: 'SECURITY'),
          ],
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : TabBarView(
              controller: _tabController,
              children: [
                _buildProfileTab(),
                _buildSettingsTab(),
                _buildReportsTab(),
                _buildSecurityTab(),
              ],
            ),
    );
  }

  Widget _buildProfileTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('General Information', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            PremiumCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CustomTextField(label: 'Business Name', controller: _businessNameController, prefixIcon: Icons.storefront_outlined),
                  const SizedBox(height: 16),
                  CustomTextField(label: 'Owner Name', controller: _ownerNameController, prefixIcon: Icons.person_outline_rounded),
                  const SizedBox(height: 16),
                  CustomTextField(label: 'Business Category', controller: _categoryController, prefixIcon: Icons.category_outlined),
                ],
              ),
            ),
            const SizedBox(height: 24),
            Text('Contact Details', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            PremiumCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  CustomTextField(label: 'Store Address', controller: _addressController, prefixIcon: Icons.location_on_outlined, maxLines: 2),
                  const SizedBox(height: 16),
                  CustomTextField(label: 'Phone Number', controller: _phoneController, prefixIcon: Icons.phone_outlined, keyboardType: TextInputType.phone),
                  const SizedBox(height: 16),
                  CustomTextField(label: 'Login Email', controller: _emailController, prefixIcon: Icons.email_outlined, enabled: false),
                ],
              ),
            ),
            const SizedBox(height: 32),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isSaving ? null : _saveProfile,
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : const Text('SAVE CHANGES'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSettingsTab() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Shop Status', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        PremiumCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              SwitchListTile(
                title: Text('Store Visibility', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                subtitle: const Text('Allow customers to scan products'),
                value: _businessData?['isStoreOpen'] ?? true,
                activeColor: Colors.green,
                onChanged: (v) => _toggleSetting('isStoreOpen', v),
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: Text('UPI Payments', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                subtitle: const Text('Accept direct digital payments'),
                value: _businessData?['isUpiEnabled'] ?? true,
                activeColor: Colors.blue,
                onChanged: (v) => _toggleSetting('isUpiEnabled', v),
              ),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Text('Business Hours', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        PremiumCard(
          padding: EdgeInsets.zero,
          child: ListTile(
            leading: const Icon(Icons.access_time_rounded, color: AppTheme.primary),
            title: Text('Current Working Hours', style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w500)),
            subtitle: Text(_businessData?['workingHours'] ?? '09:00 AM - 09:00 PM'),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () async {
              final result = await _showWorkingHoursDialog();
              if (result != null) _toggleSetting('workingHours', result);
            },
          ),
        ),
      ],
    );
  }

  Future<String?> _showWorkingHoursDialog() async {
    String hours = _businessData?['workingHours'] ?? '09:00 AM - 09:00 PM';
    return showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Set Working Hours', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
        content: CustomTextField(
          label: 'Hours',
          controller: TextEditingController(text: hours),
          hint: 'e.g. 10:00 AM - 08:00 PM',
          onChanged: (v) => hours = v,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          ElevatedButton(onPressed: () => Navigator.pop(ctx, hours), child: const Text('SAVE')),
        ],
      ),
    );
  }

  Widget _buildReportsTab() {
    return FutureBuilder<Map<String, dynamic>>(
      future: context.read<DbService>().getSettlementSummary(context.read<AuthService>().currentUser!.uid),
      builder: (context, snapshot) {
        final summary = snapshot.data ?? {'totalSales': 0.0, 'totalOrders': 0, 'pendingSettlement': 0.0};
        
        return ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Quick Insights', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            PremiumCard(
              color: AppTheme.primary,
              padding: const EdgeInsets.all(24),
              child: Column(
                children: [
                  Text('Total Sales Volume', style: TextStyle(color: Colors.white.withOpacity(0.7), fontSize: 13, letterSpacing: 0.5)),
                  const SizedBox(height: 8),
                  Text('₹${summary['totalSales'].toStringAsFixed(2)}',
                      style: GoogleFonts.outfit(color: Colors.white, fontSize: 36, fontWeight: FontWeight.bold)),
                  const Padding(padding: EdgeInsets.symmetric(vertical: 20), child: Divider(color: Colors.white12)),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildSummaryItem('ORDERS', summary['totalOrders'].toString()),
                      _buildSummaryItem('SETTLEMENT', '₹${summary['pendingSettlement'].toStringAsFixed(2)}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 32),
            Text('Export Data', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton.icon(
                onPressed: () async {
                   final user = context.read<AuthService>().currentUser;
                   final ordersSnap = await context.read<DbService>().getBusinessOrders(user!.uid).first;
                   await context.read<ExportService>().generateAndShareExcel(ordersSnap.docs, null, null, null);
                },
                icon: const Icon(Icons.description_outlined),
                label: const Text('DOWNLOAD EXCEL REPORT'),
                style: ElevatedButton.styleFrom(backgroundColor: Colors.green[600]),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildSummaryItem(String label, String value) {
    return Column(
      children: [
        Text(label, style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1)),
        const SizedBox(height: 6),
        Text(value, style: GoogleFonts.outfit(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }

  Widget _buildSecurityTab() {
    final businessId = context.read<AuthService>().currentUser?.uid;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('Team Access', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        StreamBuilder<QuerySnapshot>(
          stream: context.read<DbService>().getEmployees(businessId!),
          builder: (context, snapshot) {
            if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
            final employees = snapshot.data!.docs;

            if (employees.isEmpty) {
              return PremiumCard(
                padding: const EdgeInsets.all(32),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.people_outline, size: 48, color: Colors.grey[300]),
                      const SizedBox(height: 12),
                      Text('No employees added yet', style: TextStyle(color: Colors.grey[500])),
                    ],
                  ),
                ),
              );
            }

            return Column(
              children: employees.map((doc) {
                final data = doc.data() as Map<String, dynamic>;
                final isDisabled = data['isDisabled'] ?? false;
                return PremiumCard(
                  padding: EdgeInsets.zero,
                  child: SwitchListTile(
                    secondary: CircleAvatar(
                      backgroundColor: AppTheme.primary,
                      child: Text(data['name']?[0].toUpperCase() ?? 'E', style: const TextStyle(color: Colors.white)),
                    ),
                    title: Text(data['name'] ?? 'Employee', style: GoogleFonts.outfit(fontWeight: FontWeight.w600)),
                    subtitle: Text(data['email'] ?? '', style: const TextStyle(fontSize: 12)),
                    value: !isDisabled,
                    activeColor: Colors.green,
                    onChanged: (v) => context.read<DbService>().updateEmployeeStatus(doc.id, !v),
                  ),
                );
              }).toList(),
            );
          },
        ),
        const SizedBox(height: 40),
        Text('Account Actions', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          height: 56,
          child: OutlinedButton.icon(
            onPressed: _signOut,
            icon: const Icon(Icons.logout_rounded, color: Colors.red),
            label: const Text('LOGOUT', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.red),
            ),
          ),
        ),
      ],
    );
  }
}
