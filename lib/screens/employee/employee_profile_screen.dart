import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../../services/auth_service.dart';
import '../../services/db_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_card.dart';
import '../welcome_screen.dart';

class EmployeeProfileScreen extends StatefulWidget {
  const EmployeeProfileScreen({super.key});

  @override
  State<EmployeeProfileScreen> createState() => _EmployeeProfileScreenState();
}

class _EmployeeProfileScreenState extends State<EmployeeProfileScreen> {
  bool _isLoading = true;
  Map<String, dynamic>? _employeeData;
  Map<String, dynamic>? _stats;

  @override
  void initState() {
    super.initState();
    _fetchProfileData();
  }

  Future<void> _fetchProfileData() async {
    setState(() => _isLoading = true);
    final user = context.read<AuthService>().currentUser;
    if (user != null) {
      final db = context.read<DbService>();
      final data = await db.getEmployeeWithBusiness(user.uid);
      final stats = await db.getEmployeeDailyStats(user.uid);
      
      if (mounted) {
        setState(() {
          _employeeData = data;
          _stats = stats;
          _isLoading = false;
        });
      }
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
        title: Text('My Work Profile', style: GoogleFonts.outfit(fontWeight: FontWeight.bold)),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildProfileHeader(),
                  const SizedBox(height: 32),

                  Text('Work Details', style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  PremiumCard(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      children: [
                        _buildDetailRow(Icons.storefront_rounded, 'Assigned Store', _employeeData?['businessName'] ?? 'N/A'),
                        const Divider(height: 24),
                        _buildDetailRow(Icons.badge_outlined, 'Employee ID', context.read<AuthService>().currentUser?.uid.substring(0, 8).toUpperCase() ?? 'N/A'),
                        const Divider(height: 24),
                        _buildDetailRow(Icons.email_outlined, 'Work Email', _employeeData?['email'] ?? 'N/A'),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                  Text("Today's Performance", style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _buildStatCard(
                        'VERIFIED',
                        _stats?['verifications']?.toString() ?? '0',
                        Colors.green,
                        Icons.check_circle_outline_rounded,
                      ),
                      const SizedBox(width: 16),
                      _buildStatCard(
                        'SAMPLED',
                        _stats?['spotChecks']?.toString() ?? '0',
                        Colors.blue,
                        Icons.radar_rounded,
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  PremiumCard(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      children: [
                        const Icon(Icons.history_rounded, size: 20, color: Colors.grey),
                        const SizedBox(width: 12),
                        Text('Last Activity:', style: TextStyle(color: Colors.grey[600], fontSize: 13)),
                        const Spacer(),
                        Text(
                          _stats?['lastActive'] != null
                              ? DateFormat('hh:mm a').format(_stats!['lastActive'])
                              : 'No activity registered',
                          style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 13),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),
                  _buildSectionHeader('Roles & Permissions'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _buildPermissionBadge('Verification Agent'),
                      _buildPermissionBadge('Spot Check Access'),
                      _buildPermissionBadge('Discreet Logs'),
                    ],
                  ),

                  const SizedBox(height: 48),
                  SizedBox(
                    width: double.infinity,
                    height: 56,
                    child: OutlinedButton.icon(
                      onPressed: _signOut,
                      icon: const Icon(Icons.logout_rounded, color: Colors.red),
                      label: const Text('LOGOUT', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(side: const BorderSide(color: Colors.red)),
                    ),
                  ),
                  const SizedBox(height: 24),
                ],
              ),
            ),
    );
  }

  Widget _buildProfileHeader() {
    return Center(
      child: Column(
        children: [
          CircleAvatar(
            radius: 40,
            backgroundColor: AppTheme.primary,
            child: Text(
              (_employeeData?['name']?[0] ?? 'E').toUpperCase(),
              style: const TextStyle(fontSize: 32, fontWeight: FontWeight.bold, color: Colors.white),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            _employeeData?['name'] ?? 'Employee',
            style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 4),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            decoration: BoxDecoration(
              color: AppTheme.primary.withOpacity(0.1),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Text(
              'ACTIVE AGENT',
              style: TextStyle(color: AppTheme.primary, fontSize: 10, fontWeight: FontWeight.bold, letterSpacing: 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Text(
        title,
        style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
      ),
    );
  }

  Widget _buildDetailRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: Colors.grey.withOpacity(0.05), borderRadius: BorderRadius.circular(8)),
          child: Icon(icon, size: 20, color: AppTheme.primary),
        ),
        const SizedBox(width: 16),
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: 0.5)),
            Text(value, style: GoogleFonts.outfit(fontSize: 15, fontWeight: FontWeight.w600)),
          ],
        ),
      ],
    );
  }

  Widget _buildStatCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: PremiumCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Icon(icon, color: color, size: 28),
            const SizedBox(height: 12),
            Text(
              value,
              style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold, color: color),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.grey[500], letterSpacing: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildPermissionBadge(String label) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.verified_user_rounded, color: Colors.green, size: 14),
          const SizedBox(width: 8),
          Text(label, style: GoogleFonts.outfit(fontSize: 13, fontWeight: FontWeight.w500)),
        ],
      ),
    );
  }
}
