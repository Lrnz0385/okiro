import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Stack(
        children: [
          // Background decorations
          Positioned(top: 150, left: 20, child: _buildCloudDecoration(width: 40)),
          Positioned(top: 300, right: 30, child: _buildCloudDecoration(width: 60)),
          Positioned(bottom: 100, left: 50, child: const Icon(Icons.nightlight_round, color: Colors.white10, size: 40)),
          
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20.0, vertical: 10),
                child: Row(
                  children: [
                    Image.asset('assets/images/logo.png', height: 40),
                    const SizedBox(width: 10),
                    Text(
                      'Profile',
                      style: GoogleFonts.pixelifySans(
                        fontSize: 32,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      const SizedBox(height: 20),
                      // Mock Avatar
                      Container(
                        width: 100,
                        height: 100,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          shape: BoxShape.circle,
                          border: Border.all(color: const Color(0xFF3F51B5), width: 4),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.3),
                              offset: const Offset(4, 4),
                              blurRadius: 0,
                            ),
                          ],
                        ),
                        child: const Icon(Icons.person, size: 60, color: Colors.black),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'PixelUser_01',
                        style: GoogleFonts.pixelifySans(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      Text(
                        'user@okiro.app',
                        style: GoogleFonts.dotGothic16(
                          fontSize: 16,
                          color: Colors.white54,
                        ),
                      ),
                      const SizedBox(height: 40),
                      // Settings Options
                      _buildProfileOption(Icons.settings, 'Settings'),
                      _buildProfileOption(Icons.notifications, 'Notifications'),
                      _buildProfileOption(Icons.security, 'Privacy & Security'),
                      _buildProfileOption(Icons.help_outline, 'Help & Support'),
                      const SizedBox(height: 20),
                      _buildProfileOption(Icons.logout, 'Log Out', isLast: true, color: Colors.redAccent),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCloudDecoration({double width = 40}) {
    return Container(
      width: width,
      height: 12,
      decoration: BoxDecoration(
        color: Colors.white12,
        borderRadius: BorderRadius.circular(2),
      ),
    );
  }

  Widget _buildProfileOption(IconData icon, String title, {bool isLast = false, Color color = Colors.white}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
      ),
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(
          title,
          style: GoogleFonts.dotGothic16(
            fontSize: 18,
            color: color,
          ),
        ),
        trailing: const Icon(Icons.chevron_right, color: Colors.white24),
        onTap: () {},
      ),
    );
  }
}
