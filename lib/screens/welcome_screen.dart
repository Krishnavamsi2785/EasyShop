import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/app_theme.dart';
import '../widgets/premium_card.dart';
import 'business/business_auth_screen.dart';
import 'customer/customer_auth_screen.dart';
import 'employee/employee_login_screen.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 20.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 48),
              Hero(
                tag: 'app_logo',
                child: Image.asset(
                  'assets/logo.png',
                  height: 100,
                  errorBuilder: (_, __, ___) => Icon(
                    Icons.shopping_bag_outlined,
                    size: 80,
                    color: AppTheme.secondary,
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'Easy Shop',
                textAlign: TextAlign.center,
                style: GoogleFonts.outfit(
                  fontSize: 40,
                  fontWeight: FontWeight.bold,
                  letterSpacing: -1,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Seamless shopping, secure retail.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16,
                  color: isDark ? Colors.grey[400] : Colors.grey[600],
                ),
              ),
              const Spacer(),
              Text(
                'Select your role',
                style: GoogleFonts.outfit(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white70 : AppTheme.primary,
                ),
              ),
              const SizedBox(height: 16),
              _buildRoleTile(
                context,
                title: 'Business Owner',
                subtitle: 'Manage inventory and analytics',
                icon: Icons.storefront_rounded,
                color: AppTheme.primary,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BusinessAuthScreen())),
              ),
              _buildRoleTile(
                context,
                title: 'Customer',
                subtitle: 'Scan, pay, and go instantly',
                icon: Icons.qr_code_scanner_rounded,
                color: AppTheme.secondary,
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => CustomerAuthScreen())),
              ),
              _buildRoleTile(
                context,
                title: 'Employee',
                subtitle: 'Verify orders and spot checks',
                icon: Icons.shield_outlined,
                color: const Color(0xFF4A90E2),
                onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EmployeeLoginScreen())),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildRoleTile(
    BuildContext context, {
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required VoidCallback onTap,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PremiumCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(icon, size: 28, color: color),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.outfit(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13,
                    color: isDark ? Colors.grey[400] : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: Colors.grey[400]),
        ],
      ),
    );
  }
}
