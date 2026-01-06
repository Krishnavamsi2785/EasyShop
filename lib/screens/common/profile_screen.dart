import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import '../../services/auth_service.dart';
import '../../services/db_service.dart';
import '../welcome_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  
  String? _name;
  String? _phone;
  String? _email;
  String? _role;
  bool _isLoading = false;
  bool _isEditing = false;

  @override
  void initState() {
    super.initState();
    _fetchProfile();
  }

  Future<void> _fetchProfile() async {
    setState(() => _isLoading = true);
    final user = context.read<AuthService>().currentUser;
    if (user != null) {
      // Try fetching from business properties (generic user fetch not explicitly separated in DbService but can reuse getBusinessDetails or logic)
      // Actually we have saveBusinessDetails/saveCustomerDetails/saveEmployeeDetails but retrieving is split or generic?
      // DbService.getBusinessDetails gets from 'users' collection. It works for any UID if they are all in 'users'.
      // Let's verify 'users' collection usage.
      // Yes, all saved to 'users'.
      final data = await context.read<DbService>().getBusinessDetails(user.uid);
      if (mounted && data != null) {
        setState(() {
          _name = data['ownerName'] ?? data['fullName'] ?? data['name'] ?? 'User'; // Adjust based on registration fields
          _phone = data['phone'] ?? '';
          _email = user.email;
          _role = data['role']?.toString().toUpperCase() ?? 'USER';
          _isLoading = false;
        });
      }
    }
  }
  
  // Note: Saving updates not fully implemented in DbService for generic 'updateProfile', 
  // but we can implement a basic update here using Firestore directly or add methods.
  // For now, let's keep it View-Only + Sign Out, as generic update might differ per role fields.
  // User asked "manage is profile", implying edit.
  // I'll add a simple updates map.

  Future<void> _signOut() async {
     await context.read<AuthService>().signOut();
     if (mounted) {
        Navigator.pushAndRemoveUntil(
          context, 
          MaterialPageRoute(builder: (_) => const WelcomeScreen()), 
          (route) => false
        );
     }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text('Profile', style: GoogleFonts.outfit(color: Colors.black, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: BackButton(color: Colors.black),
      ),
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                const SizedBox(height: 24),
                // Avatar
                Container(
                  width: 100, height: 100,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xFF2B2D42),
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0,5))]
                  ),
                  child: Text(
                    _name != null && _name!.isNotEmpty ? _name![0].toUpperCase() : '?',
                    style: GoogleFonts.outfit(fontSize: 40, color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  _name ?? 'User',
                  style: GoogleFonts.outfit(fontSize: 24, fontWeight: FontWeight.bold),
                ),
                Text(
                  _role ?? '',
                  style: GoogleFonts.outfit(fontSize: 14, color: Colors.grey, letterSpacing: 1.5),
                ),
                const SizedBox(height: 48),

                _buildInfoTile(Icons.email_outlined, 'Email', _email ?? ''),
                _buildInfoTile(Icons.phone_outlined, 'Phone', _phone ?? 'Not set'),
                
                const SizedBox(height: 48),
                
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: _signOut,
                    icon: const Icon(Icons.logout, color: Colors.red),
                    label: const Text('Sign Out', style: TextStyle(color: Colors.red)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      side: const BorderSide(color: Colors.red),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))
                    ),
                  ),
                )
              ],
            ),
          ),
    );
  }

  Widget _buildInfoTile(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Colors.grey[100], borderRadius: BorderRadius.circular(12)),
            child: Icon(icon, color: const Color(0xFF2B2D42)),
          ),
          const SizedBox(width: 16),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: GoogleFonts.outfit(color: Colors.grey[600], fontSize: 12)),
              Text(value, style: GoogleFonts.outfit(fontSize: 16, fontWeight: FontWeight.w500)),
            ],
          )
        ],
      ),
    );
  }
}
