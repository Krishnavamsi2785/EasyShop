import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_card.dart';
import 'employee_profile_screen.dart';
import 'unified_scanner_screen.dart';

class EmployeeHomeScreen extends StatelessWidget {
  const EmployeeHomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final user = context.watch<AuthService>().currentUser;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Image.asset('assets/logo.png', height: 32, errorBuilder: (_, __, ___) => Text('EasyShop', style: GoogleFonts.outfit(fontWeight: FontWeight.bold))),
        centerTitle: false,
        actions: [
          IconButton(
            icon: Icon(Icons.account_circle_outlined, color: isDark ? Colors.white70 : AppTheme.primary),
            onPressed: () {
               Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeProfileScreen()));
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Employee Hub',
              style: TextStyle(fontSize: 14, color: Colors.grey[600], letterSpacing: 1.2, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 4),
            Text(
              user?.displayName ?? 'Welcome Back!',
              style: GoogleFonts.outfit(
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 40),
            
            PremiumCard(
              onTap: () {
                Navigator.push(context, MaterialPageRoute(builder: (context) => const UnifiedScannerScreen()));
              },
              color: AppTheme.primary,
              padding: const EdgeInsets.all(32),
              borderRadius: 24,
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      size: 64,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 32),
                  Text(
                    'Unified Scanner',
                    style: GoogleFonts.outfit(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Scan product QR codes or customer order receipts.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15,
                      color: Colors.white70,
                    ),
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            Text(
              'Quick Tasks',
              style: GoogleFonts.outfit(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: _buildTaskCard(
                    'Profile',
                    Icons.person_outline_rounded,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeProfileScreen())),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildTaskCard(
                    'Notifications',
                    Icons.notifications_none_rounded,
                    () {},
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTaskCard(String title, IconData icon, VoidCallback onTap) {
    return PremiumCard(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Icon(icon, size: 28, color: AppTheme.primary),
          const SizedBox(height: 12),
          Text(
            title,
            style: GoogleFonts.outfit(fontWeight: FontWeight.w600, fontSize: 16),
          ),
        ],
      ),
    );
  }
}
