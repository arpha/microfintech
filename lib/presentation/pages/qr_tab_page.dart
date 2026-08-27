import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/presentation/widgets/tenant_qr_dialog.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/presentation/pages/scan_qr_page.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/presentation/widgets/tenant_join_dialog.dart';
import 'package:qr_flutter/qr_flutter.dart';

class QrTabPage extends StatefulWidget {
  const QrTabPage({super.key});

  @override
  State<QrTabPage> createState() => _QrTabPageState();
}

class _QrTabPageState extends State<QrTabPage> {
  String? _tenantName;
  bool _isLoadingName = true;

  @override
  void initState() {
    super.initState();
    _fetchTenantName();
  }

  Future<void> _fetchTenantName() async {
    final tenantId = TenantService.instance.currentTenantId;
    if (tenantId != null) {
      final tenant = await FirestoreService().getTenant(tenantId);
      if (mounted) {
        setState(() {
          _tenantName = tenant?.name;
          _isLoadingName = false;
        });
      }
    } else {
      if (mounted) setState(() => _isLoadingName = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tenantId = TenantService.instance.currentTenantId;
    final tenantName = _tenantName ?? 'Grup';
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Kode QR'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Background Header Gradient
          Container(
            height: 220.h,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.primaryColor.withValues(alpha: 0.8),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(32.r),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -50.h,
                  right: -50.w,
                  child: Container(
                    width: 200.w,
                    height: 200.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 20.h,
                  left: 20.w,
                  child: Opacity(
                    opacity: 0.1,
                    child: Icon(Icons.qr_code_scanner_rounded, size: 100.sp, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),

          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
              child: Column(
                children: [
                  SizedBox(height: 20.h),
                  
                  // Info Card
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[900] : Colors.white,
                      borderRadius: BorderRadius.circular(24.r),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.05),
                          blurRadius: 15,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        Icon(Icons.auto_awesome_rounded, color: Colors.amber, size: 32.sp),
                        SizedBox(height: 12.h),
                        Text(
                          'Pindai & Beraksi',
                          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          'Gunakan Kode QR untuk akses cepat ke fitur grup Anda.',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 13.sp, color: Colors.grey[600], height: 1.5),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 32.h),

                  // Option 1: Scan QR
                  _buildActionCard(
                    icon: Icons.qr_code_scanner_rounded,
                    title: 'Pindai Kode QR',
                    subtitle: 'Scan QR Code untuk pembayaran atau bergabung ke grup.',
                    color: AppTheme.primaryColor,
                    isDark: isDark,
                    onTap: () async {
                      final result = await Navigator.push<String>(
                        context,
                        MaterialPageRoute(builder: (context) => const ScanQrPage()),
                      );
                      
                      if (result != null && mounted) {
                        // Check if it's already current tenant
                        if (result == tenantId) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Anda sudah berada di grup ini')),
                          );
                          return;
                        }

                        // Show Join Dialog with pre-filled code
                        showDialog(
                          context: context,
                          barrierDismissible: false,
                          builder: (ctx) => TenantJoinDialog(
                            initialCode: result,
                            onSuccess: () {
                              // If they successfully joined/requested, maybe redirect to selection? 
                              // For now just stay here, since it's just a request.
                            },
                          ),
                        );
                      }
                    },
                  ),
                  
                  SizedBox(height: 20.h),
                  
                  // Option 2: Show My QR
                  if (tenantId != null)
                    _buildActionCard(
                      icon: Icons.qr_code_2_rounded,
                      title: 'Kode QR Grup',
                      subtitle: 'Tunjukkan kode ini agar orang lain bisa bergabung ke "$tenantName".',
                      color: Colors.teal,
                      isDark: isDark,
                      onTap: () {
                        showDialog(
                          context: context,
                          builder: (context) => TenantQrDialog(
                            tenantId: tenantId,
                            tenantName: tenantName,
                          ),
                        );
                      },
                    ),
                    
                  SizedBox(height: 20.h),

                  // Option 3: My Member ID QR
                  _buildActionCard(
                    icon: Icons.person_pin_rounded,
                    title: 'ID Member Saya',
                    subtitle: 'Tunjukkan kode ini saat verifikasi anggota atau iuran.',
                    color: Colors.orange,
                    isDark: isDark,
                    onTap: () {
                      _showUserQrDialog(context);
                    },
                  ),
                    
                  SizedBox(height: 48.h),
                  
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[900]?.withValues(alpha: 0.5) : Colors.grey[100],
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.info_outline_rounded, color: Colors.grey[500], size: 20.sp),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            'QR Code ini aman dan hanya digunakan di dalam ekosistem SiGuyub.',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required bool isDark,
    required VoidCallback onTap,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.05),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: color.withValues(alpha: 0.1),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(24.r),
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Icon(icon, color: color, size: 32.sp),
                ),
                SizedBox(width: 20.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 17.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : const Color(0xFF1E293B),
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[500],
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(width: 8.w),
                Icon(Icons.arrow_forward_ios_rounded, color: Colors.grey[300], size: 16.sp),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showUserQrDialog(BuildContext context) {
    final user = UserService.instance.currentUser;
    if (user == null) return;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'ID Member Saya',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 8.h),
              Text(
                user.name,
                style: TextStyle(fontSize: 14.sp, color: Colors.grey),
              ),
              SizedBox(height: 24.h),
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                ),
                child: QrImageView(
                  data: user.id,
                  version: QrVersions.auto,
                  size: 200.w,
                  backgroundColor: Colors.white,
                ),
              ),
              SizedBox(height: 24.h),
              Text(
                'Tunjukkan QR ini untuk verifikasi identitas anggota.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12.sp, color: Colors.grey),
              ),
              SizedBox(height: 24.h),
              SizedBox(
                width: double.infinity,
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Tutup'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
