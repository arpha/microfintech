import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/presentation/widgets/tenant_create_dialog.dart';
import 'package:microfintech/presentation/widgets/tenant_join_dialog.dart';
import 'package:microfintech/services/tenant_service.dart';

class TenantSelectionPage extends StatefulWidget {
  final bool forceSelection;
  const TenantSelectionPage({super.key, this.forceSelection = false});

  @override
  State<TenantSelectionPage> createState() => _TenantSelectionPageState();
}

class _TenantSelectionPageState extends State<TenantSelectionPage> {
  final _firestoreService = FirestoreService();
  List<Map<String, dynamic>> _myTenants = [];
  bool _isLoadingList = true;
  
  @override
  void initState() {
    super.initState();
    _checkAutoRedirect();
    _loadMyTenants();
  }

  Future<void> _loadMyTenants() async {
    if (!mounted) return;
    setState(() => _isLoadingList = true);
    
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      try {
        final tenants = await _firestoreService.getUserTenants(user.uid).timeout(const Duration(seconds: 20));
        
        // Save joined tenant IDs for faster recovery next time
        if (tenants.isNotEmpty) {
          final prefs = await SharedPreferences.getInstance();
          final ids = tenants.map((t) => t['tenantId'] as String).toList();
          await prefs.setStringList('joined_tenant_ids', ids);
        }

        if (mounted) {
          setState(() {
            _myTenants = tenants;
            _isLoadingList = false;
          });
        }
      } catch (e) {
        print('Error loading tenants: $e');
        if (mounted) {
          setState(() {
            _isLoadingList = false;
          });
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal memuat daftar grup: $e')),
          );
        }
      }
    } else {
      if (mounted) setState(() => _isLoadingList = false);
    }
  }

  Future<void> _checkAutoRedirect() async {
    // DISABLING AUTO REDIRECT AS REQUESTED:
    // User wants to stay on the group selection page after login to manually choose a group.
    return;
    /*
    if (widget.forceSelection) return;
    
    // Check if user is already part of a tenant in DB
    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) return;

      // Get ALL user tenants to check if there are pending/rejected requests
      final allTenants = await _firestoreService.getUserTenants(user.uid);
      
      // Check if there are pending or rejected items
      final hasPendingOrRejected = allTenants.any(
        (t) => t['status'] == 'pending' || t['status'] == 'rejected'
      );
      
      // If user has pending/rejected requests, STAY here so they can see them
      if (hasPendingOrRejected) {
        return; // Don't auto-redirect
      }
      
      // If user ONLY has active tenants (or no tenants at all), proceed with redirect
      final tenantId = await _firestoreService.getUserTenantId(user.uid);
      
      if (tenantId != null && mounted) {
        await TenantService.instance.switchTenant(tenantId);
        context.go('/dashboard'); 
      }
    } catch (e) {
      print('Auto-redirect error: $e');
    }
    */
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        centerTitle: true,
        title: Text(
          'Pilih Grup',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 20.sp,
          ),
        ),
        leading: widget.forceSelection 
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                onPressed: () => context.go('/dashboard'),
              )
            : null,
        actions: [
          Container(
            margin: EdgeInsets.only(right: 8.w),
            child: IconButton(
              icon: const Icon(Icons.logout_rounded, color: Colors.white),
              onPressed: () async {
                await FirebaseAuth.instance.signOut();
                if (mounted) context.go('/login');
              },
            ),
          ),
        ],
      ),
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              AppTheme.primaryColor,
              AppTheme.primaryColor.withValues(alpha: 0.8),
              AppTheme.secondaryColor.withValues(alpha: 0.9),
            ],
          ),
        ),
        child: Stack(
          children: [
            // Decorative Background Circles
            Positioned(
              top: -100.h,
              right: -100.w,
              child: Container(
                width: 300.w,
                height: 300.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            Positioned(
              bottom: -50.h,
              left: -50.w,
              child: Container(
                width: 200.w,
                height: 200.w,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.05),
                  shape: BoxShape.circle,
                ),
              ),
            ),
            
            SafeArea(
              child: RefreshIndicator(
                onRefresh: _loadMyTenants,
                color: AppTheme.primaryColor,
                child: SingleChildScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 20.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(height: 10.h),
                      // Main Icon/Logo
                      TweenAnimationBuilder<double>(
                        duration: const Duration(milliseconds: 800),
                        tween: Tween(begin: 0.0, end: 1.0),
                        builder: (context, value, child) {
                          return Transform.scale(
                            scale: value,
                            child: Opacity(opacity: value, child: child),
                          );
                        },
                        child: Container(
                          padding: EdgeInsets.all(20.w),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            shape: BoxShape.circle,
                            border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
                          ),
                          child: Icon(
                            Icons.groups_rounded,
                            size: 60.sp,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Text(
                        'Selamat Datang!',
                        style: TextStyle(
                          fontSize: 26.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 0.5,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        'Kelola atau bergabung dengan grup Anda melalui menu di bawah ini.',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white.withValues(alpha: 0.8),
                          height: 1.4,
                        ),
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 32.h),
                      
                      // Options Row
                      Row(
                        children: [
                          Expanded(
                            child: _OptionCard(
                              icon: Icons.add_business_rounded,
                              title: 'Buat Grup',
                              subtitle: 'Jadilah Ketua',
                              color: Colors.white,
                              onTap: () => showDialog(
                                context: context, 
                                barrierDismissible: false,
                                builder: (ctx) => TenantCreateDialog(
                                   onSuccess: () => _loadMyTenants(),
                                )
                              ),
                            ),
                          ),
                          SizedBox(width: 16.w),
                          Expanded(
                            child: _OptionCard(
                              icon: Icons.group_add_rounded,
                              title: 'Gabung Grup',
                              subtitle: 'Gunakan Kode',
                              color: Colors.white,
                              onTap: () => showDialog(
                                context: context, 
                                barrierDismissible: false,
                                builder: (ctx) => TenantJoinDialog(
                                  onSuccess: () => _loadMyTenants(),
                                )
                              ),
                            ),
                          ),
                        ],
                      ),

                      // My Requests List Section
                      if (!_isLoadingList && _myTenants.isNotEmpty) ...[
                        SizedBox(height: 40.h),
                        Row(
                          children: [
                            Text(
                              'Grup Saya',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                borderRadius: BorderRadius.circular(20.r),
                              ),
                              child: Text(
                                '${_myTenants.length} Grup',
                                style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 16.h),
                        ..._myTenants.map((tenant) => _buildTenantItem(tenant)),
                      ] else if (_isLoadingList)
                        Padding(
                          padding: EdgeInsets.only(top: 100.h),
                          child: Center(
                            child: Column(
                              children: [
                                const CircularProgressIndicator(color: Colors.white),
                                SizedBox(height: 20.h),
                                Text(
                                  'Memperbarui data...',
                                  style: TextStyle(color: Colors.white.withValues(alpha: 0.7), fontSize: 14.sp),
                                ),
                              ],
                            ),
                          ),
                        )
                      else if (_myTenants.isEmpty)
                        Padding(
                          padding: EdgeInsets.only(top: 80.h),
                          child: Column(
                            children: [
                              Icon(Icons.layers_clear_rounded, size: 64.sp, color: Colors.white.withValues(alpha: 0.3)),
                              SizedBox(height: 16.h),
                              Text(
                                'Belum ada grup terdaftar',
                                style: TextStyle(color: Colors.white.withValues(alpha: 0.6), fontSize: 15.sp),
                              ),
                              SizedBox(height: 12.h),
                              TextButton.icon(
                                onPressed: _loadMyTenants,
                                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                                label: const Text('Refresh', style: TextStyle(color: Colors.white)),
                                style: TextButton.styleFrom(
                                  backgroundColor: Colors.white.withValues(alpha: 0.1),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                                ),
                              ),
                            ],
                          ),
                        ),
                         
                      SizedBox(height: 32.h),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTenantItem(Map<String, dynamic> tenant) {
    final status = tenant['status'] ?? 'pending';
    final tenantName = tenant['tenantName'] ?? 'Grup';
    final tenantId = tenant['tenantId'];
    
    final isActive = tenant['isActive'] ?? true;
    
    Color color;
    IconData icon;
    String statusText;
    
    if (!isActive) {
      color = Colors.grey;
      icon = Icons.block_flipped;
      statusText = 'Akun Dinonaktifkan';
    } else {
      switch (status) {
        case 'active':
          color = AppTheme.successColor;
          icon = Icons.verified_rounded;
          statusText = 'Aktif';
          break;
        case 'rejected':
          color = Colors.redAccent;
          icon = Icons.error_outline_rounded;
          statusText = 'Ditolak';
          break;
        default: // pending
          color = Colors.amber;
          icon = Icons.pending_actions_rounded;
          statusText = 'Menunggu Konfirmasi';
      }
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(18.r),
        border: Border.all(color: Colors.white.withValues(alpha: 0.15)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18.r),
        child: Material(
          color: Colors.transparent,
          child: ListTile(
            contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            leading: Container(
              width: 48.w,
              height: 48.w,
              decoration: BoxDecoration(
                color: color.withOpacity(0.2),
                shape: BoxShape.circle,
              ),
              child: Center(
                child: Icon(icon, color: Colors.white, size: 24.sp),
              ),
            ),
            title: Text(
              tenantName, 
              style: TextStyle(
                fontWeight: FontWeight.bold, 
                color: Colors.white,
                fontSize: 16.sp,
              )
            ),
            subtitle: Row(
              children: [
                Container(
                  width: 8.w,
                  height: 8.w,
                  decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                ),
                SizedBox(width: 6.w),
                Text(
                  statusText, 
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.7), 
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  )
                ),
              ],
            ),
            trailing: Icon(Icons.chevron_right_rounded, color: Colors.white.withValues(alpha: 0.5)),
            onTap: () async {
              if (!isActive) {
                _showInactiveDialog();
              } else if (status == 'active') {
                 await TenantService.instance.switchTenant(tenantId);
                 if (mounted) context.go('/dashboard');
              } else if (status == 'rejected') {
                 _showRejectedDialog(tenant);
              } else {
                 _showPendingInfoDialog();
              }
            },
          ),
        ),
      ),
    );
  }

  void _showPendingInfoDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          padding: EdgeInsets.all(32.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.pending_actions_rounded,
                  color: Colors.amber[700],
                  size: 48.sp,
                ),
              ),
              SizedBox(height: 24.h),
              Text(
                'Menunggu Persetujuan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Permintaan bergabung Anda sedang ditinjau oleh Admin grup ini. Mohon tunggu atau hubungi admin untuk mempercepat proses.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.6,
                ),
              ),
              SizedBox(height: 32.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.amber[700],
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                  ),
                  child: Text(
                    'Mengerti',
                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showRejectedDialog(Map<String, dynamic> tenant) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          padding: EdgeInsets.all(32.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.error_outline_rounded,
                  color: Colors.redAccent,
                  size: 48.sp,
                ),
              ),
              SizedBox(height: 24.h),
              Text(
                'Pendaftaran Ditolak',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.redAccent,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Maaf, Admin menolak permintaan bergabung Anda ke grup ini. Silakan hapus permintaan ini dan coba mendaftar ulang jika ada kesalahan data.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.6,
                ),
              ),
              SizedBox(height: 32.h),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                      ),
                      child: Text(
                        'Kembali',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _firestoreService.removeUserFromTenant(
                          tenant['tenantId'], 
                          FirebaseAuth.instance.currentUser!.uid,
                        );
                        _loadMyTenants();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.redAccent,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                      ),
                      child: Text(
                        'Hapus',
                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showInactiveDialog() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          padding: EdgeInsets.all(32.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(32.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.2),
                blurRadius: 24,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.block_flipped,
                  color: Colors.grey[700],
                  size: 48.sp,
                ),
              ),
              SizedBox(height: 24.h),
              Text(
                'Akun Dinonaktifkan',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Maaf, keanggotaan Anda di grup ini telah dinonaktifkan oleh Admin. Anda tidak dapat mengakses fitur di grup ini untuk sementara waktu.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.6,
                ),
              ),
              SizedBox(height: 32.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey[700],
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                  ),
                  child: Text(
                    'Tutup',
                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.1),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 56.w,
                    height: 56.w,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Center(
                      child: Icon(icon, color: Colors.white, size: 28.sp),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.white,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.white.withValues(alpha: 0.7),
                      fontWeight: FontWeight.w400,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
