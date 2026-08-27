import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/services/auth_service.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/accessibility_service.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/loyalty_point_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/presentation/pages/admin/tenant_settings_page.dart';
import 'package:microfintech/presentation/pages/admin/role_management_page.dart';
import 'package:microfintech/presentation/pages/admin/pending_users_page.dart';
import 'package:microfintech/presentation/widgets/tenant_create_dialog.dart';
import 'package:microfintech/presentation/widgets/tenant_join_dialog.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/storage_service.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_cropper/image_cropper.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'package:microfintech/app_config.dart';
import 'dart:io' as io;

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  final _storageService = StorageService();
  final _picker = ImagePicker();
  User? _user;
  UserModel? _userModel;
  MemberModel? _memberModel;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  List<Map<String, dynamic>> _userTenants = [];

  Future<void> _loadUserProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      _userTenants = await _firestoreService.getUserTenants(user.uid);
      final prefs = await SharedPreferences.getInstance();
      String? currentTenantId = prefs.getString('selected_tenant_id');
      
      if (currentTenantId == null && _userTenants.isNotEmpty) {
        currentTenantId = _userTenants.first['tenantId'];
      }

      if (currentTenantId != null) {
        final userData = await _firestoreService.getCurrentUser(currentTenantId, user.uid);
        if (mounted) {
          setState(() {
            _user = user;
            _userModel = userData;
            _isLoading = false;
          });
          if (userData != null) {
            final member = await _firestoreService.getMemberByUserId(currentTenantId, user.uid);
            if (mounted) setState(() => _memberModel = member);
          }
        }
      } else {
        if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _handleLogout() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Warning Gradient
              Container(
                padding: EdgeInsets.symmetric(vertical: 24.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      const Color(0xFFEF4444), // Red 500
                      const Color(0xFFB91C1C), // Red 700
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                ),
                child: Center(
                  child: Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.logout_rounded,
                      color: Colors.white,
                      size: 32.sp,
                    ),
                  ),
                ),
              ),
              
              Padding(
                padding: EdgeInsets.all(24.w),
                child: Column(
                  children: [
                    Text(
                      'Keluar Aplikasi?',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      'Apakah Anda yakin ingin keluar? Anda harus login kembali untuk mengakses akun Anda.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Theme.of(context).textTheme.bodyMedium?.color?.withOpacity(0.8),
                        height: 1.5,
                      ),
                    ),
                    SizedBox(height: 32.h),
                    
                    // Buttons
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, false),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              side: BorderSide(color: Colors.grey.withOpacity(0.3)),
                            ),
                            child: Text(
                              'Batal',
                              style: TextStyle(
                                color: Theme.of(context).textTheme.bodyMedium?.color,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFEF4444), // Red
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              elevation: 0,
                              shadowColor: const Color(0xFFEF4444).withOpacity(0.4),
                            ),
                            child: const Text(
                              'Keluar',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (confirm == true) {
      await _authService.signOut();
      if (mounted) context.go('/login');
    }
  }

  void _showAddTenantOptions() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.r))),
      builder: (context) => Container(
        padding: EdgeInsets.fromLTRB(24.w, 32.h, 24.w, 24.h),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 40.w, height: 4.h, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2.r))),
            SizedBox(height: 24.h),
            Text('Tambah Paguyuban', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
            SizedBox(height: 32.h),
            _buildActionItem(
              icon: Icons.add_business_rounded,
              title: 'Buat Paguyuban Baru',
              subtitle: 'Mulai komunitas baru sebagai pengurus',
              color: AppTheme.primaryColor,
              onTap: () {
                Navigator.pop(context);
                showDialog(context: context, builder: (ctx) => TenantCreateDialog(onSuccess: _loadUserProfile));
              },
            ),
            SizedBox(height: 16.h),
            _buildActionItem(
              icon: Icons.group_add_rounded,
              title: 'Gabung Paguyuban',
              subtitle: 'Masukkan kode untuk bergabung',
              color: AppTheme.secondaryColor,
              onTap: () {
                Navigator.pop(context);
                showDialog(context: context, builder: (ctx) => TenantJoinDialog(onSuccess: _loadUserProfile));
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActionItem({required IconData icon, required String title, required String subtitle, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(border: Border.all(color: Colors.grey[200]!), borderRadius: BorderRadius.circular(16.r)),
        child: Row(
          children: [
            Container(padding: EdgeInsets.all(12.w), decoration: BoxDecoration(color: color.withAlpha(25), borderRadius: BorderRadius.circular(12.r)), child: Icon(icon, color: color, size: 24.sp)),
            SizedBox(width: 16.w),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold)),
              Text(subtitle, style: TextStyle(fontSize: 12.sp, color: Colors.grey[600])),
            ])),
            Icon(Icons.chevron_right_rounded, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) return const Scaffold(body: Center(child: CircularProgressIndicator()));

    final email = _user?.email ?? '-';
    final name = _userModel?.name ?? _user?.displayName ?? 'Pengguna';
    final isAdmin = _userModel?.isAdmin ?? false;
    final isKetua = _userModel?.isKetua ?? false;
    final roleService = RoleService(_userModel);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 320.h,
            pinned: true,
            stretch: true,
            elevation: 0,
            backgroundColor: AppTheme.primaryColor,
            flexibleSpace: FlexibleSpaceBar(
              stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
              background: Stack(
                fit: StackFit.expand,
                children: [
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [
                          AppTheme.primaryColor,
                          AppTheme.primaryColor.withValues(alpha: 0.8),
                          AppTheme.secondaryColor.withValues(alpha: 0.6),
                        ],
                      ),
                    ),
                  ),
                  // Abstract decorative shapes
                  Positioned(
                    top: -50.h,
                    right: -50.w,
                    child: Container(
                      width: 200.w,
                      height: 200.h,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.1),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                  _buildHeaderContent(name, email),
                ],
              ),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
              ),
              child: Padding(
                padding: EdgeInsets.fromLTRB(20.w, 32.h, 20.w, 40.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (_memberModel != null) ...[
                      _buildLoyaltyCard(),
                      SizedBox(height: 28.h),
                    ],

                    if (isAdmin) ...[
                      _buildSectionHeader('MANAJEMEN'),
                      _buildMenuCard([
                        if (roleService.canAddMembers) // Using canAddMembers as proxy for management
                          _buildMenuItem(
                            icon: Icons.manage_accounts_rounded,
                            title: 'Manajemen Pengurus',
                            subtitle: 'Atur peran dan hak akses staf',
                            onTap: () async {
                              await Navigator.push(context, MaterialPageRoute(builder: (context) => const RoleManagementPage()));
                              _loadUserProfile();
                            },
                            isDark: isDark,
                          ),
                        if (roleService.canApprovePendingUsers)
                          _buildMenuItem(
                            icon: Icons.people_alt_rounded,
                            title: 'Persetujuan Anggota',
                            subtitle: 'Validasi pendaftaran anggota baru',
                            onTap: () => Navigator.push(context, MaterialPageRoute(builder: (context) => const PendingUsersPage())),
                            trailing: StreamBuilder<List<UserModel>>(
                              stream: _firestoreService.getPendingUsersStream(_userModel?.tenantId ?? ''),
                              builder: (context, snapshot) => (snapshot.data?.length ?? 0) > 0 
                                ? _buildBadge(snapshot.data!.length) 
                                : Icon(Icons.chevron_right_rounded, color: Colors.grey[400], size: 20.sp),
                            ),
                            isDark: isDark,
                          ),
                        if (roleService.canConfirmPayments)
                          _buildMenuItem(
                            icon: Icons.payments_rounded,
                            title: 'Verifikasi Pembayaran',
                            subtitle: 'Konfirmasi bukti transfer anggota',
                            onTap: () => context.push('/pending-payments'),
                            trailing: StreamBuilder<List<dynamic>>(
                              stream: _firestoreService.getPendingPaymentsStream(_userModel?.tenantId ?? ''),
                              builder: (context, snapshot) => (snapshot.data?.length ?? 0) > 0 
                                ? _buildBadge(snapshot.data!.length) 
                                : Icon(Icons.chevron_right_rounded, color: Colors.grey[400], size: 20.sp),
                            ),
                            isDark: isDark,
                          ),
                        _buildMenuItem(
                          icon: Icons.settings_rounded,
                          title: 'Pengaturan Grup',
                          subtitle: 'Konfigurasi sistem & informasi grup',
                          onTap: () => context.push('/tenant-settings'),
                          isDark: isDark,
                        ),
                      ], isDark),
                      SizedBox(height: 28.h),
                    ],

                    _buildSectionHeader('AKTIVITAS & KEAMANAN'),
                    _buildMenuCard([
                      _buildMenuItem(
                        icon: Icons.history_rounded,
                        title: 'Riwayat Aktivitas',
                        subtitle: 'Log transaksi dan interaksi Anda',
                        onTap: () {
                          final tid = _userModel?.tenantId;
                          if (tid != null) context.push(Uri(path: '/audit-logs', queryParameters: {'tenantId': tid, if (!isAdmin) 'memberId': _memberModel?.id}).toString());
                        },
                        isDark: isDark,
                      ),
                      _buildMenuItem(
                        icon: Icons.lock_outline_rounded,
                        title: 'Ubah Password',
                        subtitle: 'Perbarui kunci keamanan akun',
                        onTap: _showChangePasswordDialog,
                        isDark: isDark,
                      ),
                    ], isDark),
                    SizedBox(height: 28.h),

                    _buildSectionHeader('LAINNYA'),
                    _buildMenuCard([
                      _buildMenuItem(
                        icon: Icons.text_fields_rounded,
                        title: 'Ukuran Teks',
                        subtitle: AccessibilityService.instance.fontSizeLabel,
                        onTap: _showFontSizeDialog,
                        isDark: isDark,
                      ),
                      _buildMenuItem(
                        icon: Icons.description_outlined,
                        title: 'Syarat & Ketentuan',
                        onTap: () => launchUrl(Uri.parse('https://sites.google.com/view/siguyub/syarat-dan-ketentuan?authuser=0')),
                        isDark: isDark,
                      ),
                      _buildMenuItem(
                        icon: Icons.privacy_tip_outlined,
                        title: 'Kebijakan Privasi',
                        onTap: () => launchUrl(Uri.parse('https://sites.google.com/view/siguyub/kebijakan-privasi?authuser=0')),
                        isDark: isDark,
                      ),
                      _buildMenuItem(
                        icon: Icons.info_outline_rounded,
                        title: 'Versi Aplikasi',
                        subtitle: '2.0.1${AppConfig.instance.isDev ? ' (BETA)' : ''}',
                        showChevron: false,
                        isDark: isDark,
                      ),
                    ], isDark),
                    SizedBox(height: 40.h),

                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(horizontal: 4.w),
                      child: ElevatedButton(
                        onPressed: _handleLogout,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.withValues(alpha: 0.08),
                          foregroundColor: Colors.red,
                          elevation: 0,
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            side: BorderSide(color: Colors.red.withValues(alpha: 0.2)),
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.logout_rounded, size: 20.sp),
                            SizedBox(width: 12.w),
                            Text(
                              'Keluar Aplikasi',
                              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp, letterSpacing: 0.5),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderContent(String name, String email) {
    return Center(
      child: SingleChildScrollView(
        physics: const NeverScrollableScrollPhysics(),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Stack(
              alignment: Alignment.center,
              children: [
                Container(
                  width: 100.w,
                  height: 100.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white.withValues(alpha: 0.2), width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.1),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.all(4.w),
                  decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                  child: (_userModel?.photoUrl != null || _user?.photoURL != null)
                    ? CustomNetworkImage(
                        imageUrl: _userModel?.photoUrl ?? _user?.photoURL ?? '',
                        width: 84.r,
                        height: 84.r,
                        isCircle: true,
                      )
                    : Container(
                        width: 84.r,
                        height: 84.r,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Text(
                            name[0].toUpperCase(),
                            style: TextStyle(
                              fontSize: 28.sp,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ),
                      ),
                ),
                Positioned(
                  bottom: 0,
                  right: 4.w,
                  child: GestureDetector(
                    onTap: _showEditProfileDialog,
                    child: Container(
                      padding: EdgeInsets.all(6.w),
                      decoration: BoxDecoration(
                        color: AppTheme.secondaryColor,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: Colors.black26, blurRadius: 10, offset: const Offset(0, 4)),
                        ],
                        border: Border.all(color: Colors.white, width: 2),
                      ),
                      child: Icon(Icons.camera_alt_rounded, size: 12.sp, color: Colors.white),
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Text(
                name,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                  letterSpacing: 0.5,
                  shadows: [
                    Shadow(color: Colors.black26, blurRadius: 10, offset: const Offset(0, 2)),
                  ],
                ),
              ),
            ),
            SizedBox(height: 4.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
              margin: EdgeInsets.symmetric(horizontal: 40.w),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Text(
                email,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12.sp, color: Colors.white.withValues(alpha: 0.9), fontWeight: FontWeight.w500),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLoyaltyCard() {
    if (_memberModel == null) return const SizedBox.shrink();

    return InkWell(
      onTap: _showLoyaltyInfoDialog,
      borderRadius: BorderRadius.circular(20.r),
      child: Container(
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFF59E0B), Color(0xFFD97706), Color(0xFFB45309)],
          ),
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.orange.withValues(alpha: 0.3),
              blurRadius: 12,
              offset: const Offset(0, 6),
            )
          ],
        ),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.24),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.military_tech_rounded, color: Colors.white, size: 28.sp),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _memberModel!.loyaltyBadge,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      Text(
                        'Loyalitas Anggota',
                        style: TextStyle(fontSize: 12.sp, color: Colors.white.withValues(alpha: 0.8)),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    '${_memberModel!.points} Poin',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.orange[800],
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                      Flexible(
                        child: Text(
                          'Progress ke ${_memberModel!.nextBadgeName}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: Colors.white.withValues(alpha: 0.9),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    SizedBox(width: 8.w),
                    Text(
                      '${(_memberModel!.progressToNextBadge * 100).toInt()}%',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10.r),
                  child: LinearProgressIndicator(
                    value: _memberModel!.progressToNextBadge,
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
                    minHeight: 6.h,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showLoyaltyInfoDialog() {
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
          backgroundColor: isDark ? const Color(0xFF0F172A) : Colors.white,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                  Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                    ),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                  ),
                  child: Stack(
                    children: [
                      Positioned(
                        top: 8.h,
                        right: 8.w,
                        child: IconButton(
                          icon: Icon(Icons.help_outline_rounded, color: Colors.white.withOpacity(0.8), size: 24.sp),
                          onPressed: () {
                            // Show points info dialog
                            showDialog(
                              context: context,
                              builder: (context) => Dialog(
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
                                child: Padding(
                                  padding: EdgeInsets.all(24.w),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(Icons.stars_rounded, color: Colors.orange, size: 28.sp),
                                          SizedBox(width: 12.w),
                                          Text('Cara Dapat Poin', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
                                        ],
                                      ),
                                      SizedBox(height: 24.h),
                                      _buildPointRuleItem(Icons.payments_rounded, 'Pembayaran Iuran', '+10 s/d 20 Poin', 'Bayar iuran bulanan tepat waktu.'),
                                      _buildPointRuleItem(Icons.how_to_vote_rounded, 'Ikut Polling', '+10 Poin', 'Berpartisipasi dalam pemungutan suara.'),
                                      _buildPointRuleItem(Icons.event_available_rounded, 'Hadir Kegiatan', '+5 s/d 10 Poin', 'Hadir dalam acara/pertemuan warga.'),
                                      _buildPointRuleItem(Icons.campaign_rounded, 'Baca Pengumuman', '+10 Poin', 'Membaca pengumuman penting.'),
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
                          },
                        ),
                      ),
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 32.h),
                        child: Column(
                          children: [
                            Container(
                              padding: EdgeInsets.all(16.w),
                              decoration: BoxDecoration(
                                color: Colors.white.withValues(alpha: 0.2),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.military_tech_rounded, color: Colors.white, size: 48.sp),
                            ),
                            SizedBox(height: 16.h),
                            Text(
                              'Program Loyalitas',
                              style: TextStyle(
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              'Kumpulkan poin & tingkatkan level Anda',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.white.withValues(alpha: 0.8),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLoyaltyStep(
                        points: '0 - 49',
                        name: 'Anggota Baru',
                        desc: 'Baru bergabung dengan Grup.',
                        isActive: _memberModel!.points < 50,
                        isDark: isDark,
                      ),
                      _buildLoyaltyStep(
                        points: '50 - 150',
                        name: 'Anggota Aktif',
                        desc: 'Mulai berkontribusi dan aktif.',
                        isActive: _memberModel!.points >= 50 && _memberModel!.points <= 150,
                        isDark: isDark,
                      ),
                      _buildLoyaltyStep(
                        points: '151 - 350',
                        name: 'Anggota Sangat Aktif',
                        desc: 'Anggota andalan komunitas.',
                        isActive: _memberModel!.points >= 151 && _memberModel!.points <= 350,
                        isDark: isDark,
                      ),
                      _buildLoyaltyStep(
                        points: '351+',
                        name: 'Anggota Paling Aktif',
                        desc: 'Teladan bagi anggota lainnya.',
                        isActive: _memberModel!.points >= 351,
                        isDark: isDark,
                      ),
                      SizedBox(height: 16.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Riwayat Poin',
                            style: TextStyle(
                              fontSize: 14.sp, 
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          Text(
                            '30 hari terakhir',
                            style: TextStyle(fontSize: 11.sp, color: isDark ? Colors.white54 : Colors.grey),
                          ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      Container(
                        constraints: BoxConstraints(maxHeight: 250.h),
                        decoration: BoxDecoration(
                          color: isDark ? const Color(0xFF1E293B) : Colors.grey[50],
                          borderRadius: BorderRadius.circular(20.r),
                          border: Border.all(color: isDark ? Colors.white10 : Colors.grey[200]!),
                        ),
                        child: StreamBuilder<List<LoyaltyPointModel>>(
                          stream: _firestoreService.getLoyaltyPointsStream(
                            _memberModel!.tenantId, 
                            _memberModel!.id,
                          ),
                          builder: (context, snapshot) {
                            if (snapshot.connectionState == ConnectionState.waiting) {
                              return const Center(child: Padding(
                                padding: EdgeInsets.all(20.0),
                                child: CircularProgressIndicator(),
                              ));
                            }
                            
                            final points = snapshot.data ?? [];
                            if (points.isEmpty) {
                              return Center(
                                child: Padding(
                                  padding: EdgeInsets.all(32.w),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.history_rounded, size: 40.sp, color: isDark ? Colors.white24 : Colors.grey[300]),
                                      SizedBox(height: 8.h),
                                      Text(
                                        'Belum ada riwayat poin',
                                        style: TextStyle(color: isDark ? Colors.white38 : Colors.grey[400], fontSize: 12.sp),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }

                            return ListView.separated(
                              shrinkWrap: true,
                              padding: EdgeInsets.all(12.w),
                              itemCount: points.length,
                              separatorBuilder: (context, index) => Divider(height: 24.h, color: isDark ? Colors.white10 : Colors.grey[200]),
                              itemBuilder: (context, index) {
                                final item = points[index];
                                return Row(
                                  children: [
                                    Container(
                                      padding: EdgeInsets.all(8.w),
                                      decoration: BoxDecoration(
                                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.black.withValues(alpha: 0.02),
                                            blurRadius: 4,
                                          )
                                        ],
                                      ),
                                      child: Icon(
                                        item.category == 'payment' 
                                            ? Icons.payments_rounded 
                                            : item.category == 'poll'
                                                ? Icons.how_to_vote_rounded
                                                : Icons.stars_rounded,
                                        size: 16.sp,
                                        color: Colors.orange[700],
                                      ),
                                    ),
                                    SizedBox(width: 12.w),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            item.description,
                                            style: TextStyle(
                                              fontSize: 13.sp,
                                              fontWeight: FontWeight.bold,
                                              color: isDark ? Colors.white : Colors.black87,
                                            ),
                                          ),
                                          Text(
                                            _formatDate(item.createdAt),
                                            style: TextStyle(fontSize: 11.sp, color: isDark ? Colors.white54 : Colors.grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                    Text(
                                      '+${item.points}',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w900,
                                        color: isDark ? Colors.greenAccent[400] : Colors.green[700],
                                      ),
                                    ),
                                  ],
                                );
                              },
                            );
                          },
                        ),
                      ),
                      SizedBox(height: 24.h),
                      Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.blue.withOpacity(0.1) : Colors.blue[50],
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: isDark ? Colors.blue.withOpacity(0.3) : Colors.blue[100]!),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.lightbulb_outline_rounded, color: isDark ? Colors.blue[200] : Colors.blue[700], size: 20.sp),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Text(
                                'Point didapat dari pembayaran tepat waktu, partisipasi voting, dan kehadiran acara.',
                                style: TextStyle(
                                  fontSize: 11.sp, 
                                  color: isDark ? Colors.blue[100] : Colors.blue[800], 
                                  height: 1.4, 
                                  fontWeight: FontWeight.w500
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 24.h),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.primaryColor,
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          ),
                          child: const Text('Mengerti', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      }
    );
  }

  Widget _buildLoyaltyStep({
    required String points,
    required String name,
    required String desc,
    required bool isActive,
    required bool isDark,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 8.w,
            height: 8.h,
            margin: EdgeInsets.only(top: 6.h),
            decoration: BoxDecoration(
              color: isActive ? Colors.orange : (isDark ? Colors.grey[700] : Colors.grey[300]),
              shape: BoxShape.circle,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: isActive ? Colors.orange[800] : (isDark ? Colors.white70 : Colors.black87),
                      ),
                    ),
                    Text(
                      points,
                      style: TextStyle(
                        fontSize: 11.sp,
                        fontWeight: FontWeight.bold,
                        color: isActive ? Colors.orange[800] : (isDark ? Colors.white38 : Colors.grey),
                      ),
                    ),
                  ],
                ),
                Text(
                  desc,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: isDark ? Colors.white38 : Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title) {
    return Padding(
      padding: EdgeInsets.only(left: 8.w, bottom: 12.h), 
      child: Text(
        title, 
        style: TextStyle(
          fontSize: 12.sp, 
          fontWeight: FontWeight.w800, 
          color: Colors.grey[500], 
          letterSpacing: 1.2,
        ),
      ),
    );
  }

  Widget _buildMenuCard(List<Widget> children, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white, 
        borderRadius: BorderRadius.circular(24.r), 
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04), 
            blurRadius: 20, 
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.transparent),
      ),
      child: Column(children: children),
    );
  }

  Widget _buildMenuItem({
    required IconData icon, 
    required String title, 
    String? subtitle, 
    VoidCallback? onTap, 
    Widget? trailing, 
    Color? iconColor, 
    bool showChevron = true,
    required bool isDark,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(24.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(10.w), 
              decoration: BoxDecoration(
                color: (iconColor ?? AppTheme.primaryColor).withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(14.r),
              ), 
              child: Icon(icon, color: iconColor ?? AppTheme.primaryColor, size: 22.sp),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title, 
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 15.sp, 
                      fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : Colors.black87,
                    ),
                  ),
                  if (subtitle != null) ...[
                    SizedBox(height: 2.h),
                    Text(
                      subtitle, 
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.sp, 
                        color: isDark ? Colors.white60 : Colors.grey[600],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) trailing
            else if (showChevron) Icon(Icons.chevron_right_rounded, color: Colors.grey[300], size: 22.sp),
          ],
        ),
      ),
    );
  }

  Widget _buildBadge(int count) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h), 
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Colors.redAccent, Color(0xFFE11D48)]),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(color: Colors.red.withValues(alpha: 0.3), blurRadius: 8, offset: const Offset(0, 4)),
        ],
      ), 
      child: Text(
        count.toString(), 
        style: TextStyle(color: Colors.white, fontSize: 11.sp, fontWeight: FontWeight.bold),
      ),
    );
  }

  void _showEditProfileDialog() {
    final nameController = TextEditingController(text: _userModel?.name);
    XFile? selectedImage;
    bool isSaving = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF1E293B) : Colors.white,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Edit Profil',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      onPressed: isSaving ? null : () => Navigator.pop(context),
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                    ),
                  ],
                ),
                SizedBox(height: 32.h),
                
                // Animated Image Picker
                GestureDetector(
                  onTap: isSaving ? null : () async {
                    final pickedFile = await _picker.pickImage(source: ImageSource.gallery);
                    if (pickedFile != null) {
                      final croppedFile = await ImageCropper().cropImage(
                        sourcePath: pickedFile.path,
                        aspectRatio: const CropAspectRatio(ratioX: 1, ratioY: 1),
                        uiSettings: [
                          AndroidUiSettings(
                            toolbarTitle: 'Potong Foto',
                            toolbarColor: AppTheme.primaryColor,
                            toolbarWidgetColor: Colors.white,
                            initAspectRatio: CropAspectRatioPreset.square,
                            lockAspectRatio: true,
                          ),
                          IOSUiSettings(
                            title: 'Potong Foto',
                            aspectRatioLockEnabled: true,
                          ),
                          // WebUiSettings removed - not needed for mobile
                        ],
                      );
                      if (croppedFile != null) setDialogState(() => selectedImage = XFile(croppedFile.path));
                    }
                  },
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.all(4.w),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: AppTheme.primaryColor.withValues(alpha: 0.2),
                            width: 2,
                          ),
                        ),
                        child: CircleAvatar(
                          radius: 54.r,
                          backgroundColor: Colors.grey[100],
                          backgroundImage: selectedImage != null 
                            ? (kIsWeb ? NetworkImage(selectedImage!.path) : FileImage(io.File(selectedImage!.path))) as ImageProvider
                            : (_userModel?.photoUrl != null 
                                ? CachedNetworkImageProvider(_userModel!.photoUrl!) 
                                : (_user?.photoURL != null ? CachedNetworkImageProvider(_user!.photoURL!) : null)) as ImageProvider?,
                          child: selectedImage == null && _userModel?.photoUrl == null && _user?.photoURL == null
                            ? Icon(Icons.person_rounded, size: 50.sp, color: Colors.grey[400]) 
                            : null,
                        ),
                      ),
                      if (!isSaving)
                        Positioned(
                          bottom: 4.h,
                          right: 4.w,
                          child: Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 2),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryColor.withValues(alpha: 0.3),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                )
                              ],
                            ),
                            child: Icon(Icons.camera_alt_rounded, size: 16.sp, color: Colors.white),
                          ),
                        ),
                      if (isSaving)
                        Container(
                          width: 116.w,
                          height: 116.w,
                          decoration: BoxDecoration(
                            color: Colors.black.withValues(alpha: 0.3),
                            shape: BoxShape.circle,
                          ),
                          child: const Center(
                            child: CircularProgressIndicator(color: Colors.white),
                          ),
                        ),
                    ],
                  ),
                ),
                SizedBox(height: 32.h),

                // Premium Style TextField
                Container(
                  decoration: BoxDecoration(
                    color: Theme.of(context).brightness == Brightness.dark 
                      ? Colors.white.withValues(alpha: 0.05) 
                      : Colors.grey[50],
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: Theme.of(context).brightness == Brightness.dark 
                        ? Colors.white.withValues(alpha: 0.1) 
                        : Colors.grey[200]!,
                    ),
                  ),
                  child: TextField(
                    controller: nameController,
                    enabled: !isSaving,
                    style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600),
                    decoration: InputDecoration(
                      labelText: 'Nama Lengkap',
                      labelStyle: TextStyle(
                        color: Colors.grey[500],
                        fontSize: 14.sp,
                      ),
                      prefixIcon: Icon(Icons.person_outline_rounded, size: 20.sp, color: AppTheme.primaryColor),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    ),
                  ),
                ),
                SizedBox(height: 32.h),

                // Modern Buttons
                SizedBox(
                  width: double.infinity,
                  height: 54.h,
                  child: ElevatedButton(
                    onPressed: isSaving ? null : () async {
                      if (nameController.text.trim().isEmpty) return;
                      setDialogState(() => isSaving = true);
                      try {
                        String? photoUrl = _userModel?.photoUrl;
                        
                        // Upload to global path for cross-tenant access
                        if (selectedImage != null) {
                          photoUrl = await _storageService.uploadFile(
                            destination: 'profiles/${_user!.uid}', 
                            xFile: selectedImage,
                          );
                        }
                        
                        final newName = nameController.text.trim();
                        
                        // Update Firebase Auth profile (global)
                        await _user!.updateDisplayName(newName);
                        if (photoUrl != null) {
                          await _user!.updatePhotoURL(photoUrl);
                        }
                        await _user!.reload();
                        
                        // Sync to all user's tenants
                        // Refresh tenant list to ensure we have the latest
                        final allTenants = await _firestoreService.getUserTenants(_user!.uid);
                        debugPrint('PROFILE_SYNC: Syncing to ${allTenants.length} tenants');
                        
                        for (final tenant in allTenants) {
                          try {
                            final tid = tenant['tenantId'] as String;
                            debugPrint('PROFILE_SYNC: Updating tenant $tid');
                            await _firestoreService.updateUser(
                              tid, 
                              _user!.uid, 
                              {'name': newName, 'photoUrl': photoUrl},
                            );
                          } catch (e) {
                            debugPrint('PROFILE_SYNC: Failed to update tenant ${tenant['tenantId']}: $e');
                          }
                        }
                        
                        Navigator.pop(context);
                        _loadUserProfile();
                      } catch (e) {
                        setDialogState(() => isSaving = false);
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('Gagal memperbarui profil: $e'),
                            behavior: SnackBarBehavior.floating,
                            backgroundColor: Colors.redAccent,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                    ),
                    child: Text(
                      isSaving ? 'Menyimpan...' : 'Simpan Perubahan',
                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showFontSizeDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDS) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
          child: Container(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header Icon
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.text_fields_rounded,
                    color: AppTheme.primaryColor,
                    size: 32.sp,
                  ),
                ),
                SizedBox(height: 16.h),
                // Title
                Text(
                  'Ukuran Teks',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  'Pilih ukuran teks yang nyaman untuk Anda',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 24.h),
                // Options
                ...FontSizeOption.values.map((option) {
                  final isSelected = AccessibilityService.instance.fontSizeOption == option;
                  final label = option.name[0].toUpperCase() + option.name.substring(1);
                  final sampleSize = option == FontSizeOption.normal ? 14.sp : option == FontSizeOption.large ? 16.sp : 18.sp;
                  
                  return Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: InkWell(
                      onTap: () {
                        AccessibilityService.instance.setFontSize(option);
                        Navigator.pop(context);
                        setState(() {});
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: isSelected 
                              ? AppTheme.primaryColor.withOpacity(0.1) 
                              : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50]),
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(
                            color: isSelected ? AppTheme.primaryColor : Colors.transparent,
                            width: 2,
                          ),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 24.w,
                              height: 24.w,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isSelected ? AppTheme.primaryColor : Colors.transparent,
                                border: Border.all(
                                  color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.grey[600]! : Colors.grey[400]!),
                                  width: 2,
                                ),
                              ),
                              child: isSelected 
                                  ? Icon(Icons.check_rounded, color: Colors.white, size: 16.sp)
                                  : null,
                            ),
                            SizedBox(width: 16.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    label,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                                      color: isSelected ? AppTheme.primaryColor : null,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    'Contoh teks',
                                    style: TextStyle(
                                      fontSize: sampleSize,
                                      color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showChangePasswordDialog() {
    final curPassController = TextEditingController();
    final newPassController = TextEditingController();
    final confPassController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool loading = false;
    bool obsCur = true;
    bool obsNew = true;
    bool obsConf = true;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDS) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
          child: SingleChildScrollView(
            child: Container(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header Icon
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.lock_reset_rounded,
                    color: AppTheme.primaryColor,
                    size: 32.sp,
                  ),
                ),
                SizedBox(height: 16.h),
                // Title
                Text(
                  'Ubah Password',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  'Masukkan password lama dan baru Anda',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 24.h),
                // Form
                Form(
                  key: formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: curPassController,
                        obscureText: obsCur,
                        decoration: InputDecoration(
                          labelText: 'Password Saat Ini',
                          prefixIcon: Icon(Icons.lock_outline_rounded, size: 20.sp),
                          suffixIcon: IconButton(
                            icon: Icon(obsCur ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20.sp),
                            onPressed: () => setDS(() => obsCur = !obsCur),
                          ),
                          filled: true,
                          fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                        ),
                        validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 16.h),
                      TextFormField(
                        controller: newPassController,
                        obscureText: obsNew,
                        decoration: InputDecoration(
                          labelText: 'Password Baru',
                          prefixIcon: Icon(Icons.lock_rounded, size: 20.sp),
                          suffixIcon: IconButton(
                            icon: Icon(obsNew ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20.sp),
                            onPressed: () => setDS(() => obsNew = !obsNew),
                          ),
                          filled: true,
                          fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                        ),
                        validator: (v) => v!.length < 6 ? 'Minimal 6 karakter' : null,
                      ),
                      SizedBox(height: 16.h),
                      TextFormField(
                        controller: confPassController,
                        obscureText: obsConf,
                        decoration: InputDecoration(
                          labelText: 'Konfirmasi Password',
                          prefixIcon: Icon(Icons.lock_clock_rounded, size: 20.sp),
                          suffixIcon: IconButton(
                            icon: Icon(obsConf ? Icons.visibility_off_rounded : Icons.visibility_rounded, size: 20.sp),
                            onPressed: () => setDS(() => obsConf = !obsConf),
                          ),
                          filled: true,
                          fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                        ),
                        validator: (v) => v != newPassController.text ? 'Password tidak sama' : null,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24.h),
                // Action Buttons
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: loading ? null : () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.5)),
                        ),
                        child: Text('Batal', style: TextStyle(fontSize: 14.sp)),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: loading ? null : () async {
                          if (!formKey.currentState!.validate()) return;
                          setDS(() => loading = true);
                          try {
                            await _authService.updatePassword(currentPassword: curPassController.text, newPassword: newPassController.text);
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('Password berhasil diubah'),
                                backgroundColor: AppTheme.successColor,
                              ),
                            );
                          } catch (e) {
                            setDS(() => loading = false);
                            ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal: $e')));
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          elevation: 0,
                        ),
                        child: loading
                            ? SizedBox(
                                width: 20.w,
                                height: 20.w,
                                child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text('Simpan', style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          ),
        ),
      ),
    );
  }

  String _getFontSizeLabel() => AccessibilityService.instance.fontSizeLabel;

  String _formatDate(DateTime date) {
    final months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Agu', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildPointRuleItem(IconData icon, String title, String points, String desc) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(icon, color: Colors.orange[800], size: 20.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Expanded(
                      child: Text(
                        title, 
                        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(points, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: Colors.green)),
                  ],
                ),
                Text(desc, style: TextStyle(fontSize: 12.sp, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
