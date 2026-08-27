import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/broadcast_model.dart';
import 'package:microfintech/data/models/poll_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:intl/intl.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_input_dialog.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_detail_dialog.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:microfintech/services/emergency_alarm_service.dart';
import 'package:microfintech/services/tenant_service.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;
  String? _tenantName;
  UserModel? _currentUser;
  RoleService? _roleService;

  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  List<Map<String, dynamic>> _userTenants = [];
  String? _groupName;
  bool _showLoadingActions = false;
  String _debugStatus = 'Memualai...';

  @override
  void initState() {
    super.initState();
    _loadTenantInfo();
    // Stop alarm if it's playing (e.g. app opened from notification)
    EmergencyAlarmService().stopAlarm();
    
    // Safety: Show actions if loading takes too long
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _tenantId == null) {
        setState(() => _showLoadingActions = true);
      }
    });
  }



  Future<void> _loadTenantInfo() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid != null) {
        // Safety: If loading takes too long (e.g. 5 seconds), force redirect to selection
        // This handles cases where firestore might hang or return empty silently
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted && _tenantId == null) {
            print('DEBUG: Loading timeout - forcing redirect');
            context.go('/tenant-selection');
          }
        });

        // 1. Get all tenants for this user
        final tenants = await _firestoreService.getUserTenants(uid);
        print('DEBUG: Found ${tenants.length} tenants');
        
        if (mounted) {
          setState(() => _debugStatus = 'Ditemukan ${tenants.length} paguyuban. Memuat detail...');
        }
        
        if (tenants.isNotEmpty) {
          String? selectedTenantId;
          
          // 2. Check SharedPrefs for previously selected tenant
          final prefs = await SharedPreferences.getInstance();
          final storedTenantId = prefs.getString('selected_tenant_id');
          
          // Validate if stored ID still exists in user's tenants
          if (storedTenantId != null && tenants.any((t) => t['tenantId'] == storedTenantId)) {
            selectedTenantId = storedTenantId;
          } else {
            selectedTenantId = tenants.first['tenantId'];
          }

          setState(() => _debugStatus = 'Menyiapkan tampilan dashboard...');
          final tenant = await _firestoreService.getTenant(selectedTenantId!);
          final user = await _firestoreService.getCurrentUser(selectedTenantId, uid);
          
          if (mounted) {
            setState(() {
              _userTenants = tenants;
              _tenantId = selectedTenantId;
              _tenantName = tenant?.name ?? 'Paguyuban';
              _currentUser = user;
              _roleService = RoleService(user);
            });
          }
        } else {
          // No tenants found for this user (e.g. new registration)
          setState(() => _debugStatus = 'Tidak ada paguyuban. Mengalihkan...');
          print('DEBUG: No tenants found - redirecting');
          if (mounted) {
            context.go('/tenant-selection');
          }
        }
      } else {
        setState(() => _debugStatus = 'User ID tidak ditemukan (belum login)');
      }
    } catch (e) {
      print('Error loading tenant info: $e');
      if (mounted) {
        setState(() {
          _debugStatus = 'Error: $e';
          _showLoadingActions = true;
        });
      }
    }
  }

  Future<void> _switchTenant(String newTenantId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_tenant_id', newTenantId);
    
    // Reload dashboard
    setState(() {
       _tenantId = null; // Trigger loading state
    });
    _loadTenantInfo();
  }

  void _showTenantSwitcherDialog() {
    String searchQuery = '';
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final isDark = Theme.of(context).brightness == Brightness.dark;
            final filteredTenants = _userTenants.where((tenant) {
              final name = (tenant['tenantName'] as String? ?? '').toLowerCase();
              return name.contains(searchQuery.toLowerCase());
            }).toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.72,
              clipBehavior: Clip.antiAlias,
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF0F172A) : Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.35),
                    blurRadius: 28,
                    offset: const Offset(0, -8),
                  ),
                ],
              ),
              child: Column(
                children: [
                  SizedBox(height: 12.h),
                  // Drag Handle Indicator
                  Container(
                    width: 48.w,
                    height: 5.h,
                    decoration: BoxDecoration(
                      color: isDark ? Colors.grey[700] : Colors.grey[300],
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // Header Title & Close Button
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            'Ganti Grup',
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.w800,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => Navigator.pop(context),
                            borderRadius: BorderRadius.circular(20.r),
                            child: Container(
                              padding: EdgeInsets.all(7.w),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade100,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.close_rounded, size: 18.sp, color: isDark ? Colors.white70 : Colors.grey[700]),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // Search Bar Input
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(18.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.03),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: TextField(
                        onChanged: (val) => setModalState(() => searchQuery = val),
                        textAlignVertical: TextAlignVertical.center,
                        style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black),
                        decoration: InputDecoration(
                          hintText: 'Cari grup...',
                          hintStyle: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[500], fontSize: 14.sp),
                          prefixIcon: Padding(
                            padding: EdgeInsets.only(left: 14.w, right: 10.w),
                            child: Icon(Icons.search_rounded, color: AppTheme.primaryColor, size: 22.sp),
                          ),
                          prefixIconConstraints: BoxConstraints(
                            minWidth: 44.w,
                            minHeight: 44.h,
                          ),
                          isDense: true,
                          filled: true,
                          fillColor: isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC),
                          contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 12.h),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18.r),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18.r),
                            borderSide: BorderSide(
                              color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade200,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(18.r),
                            borderSide: BorderSide(color: AppTheme.primaryColor, width: 1.8),
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // Group List
                  Expanded(
                    child: filteredTenants.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.search_off_rounded, size: 48.sp, color: Colors.grey[400]),
                                SizedBox(height: 12.h),
                                Text(
                                  'Grup tidak ditemukan',
                                  style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600], fontSize: 14.sp),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.symmetric(horizontal: 20.w),
                            itemCount: filteredTenants.length,
                            separatorBuilder: (context, index) => SizedBox(height: 12.h),
                            itemBuilder: (context, index) {
                              final tenant = filteredTenants[index];
                              final isSelected = tenant['tenantId'] == _tenantId;
                              final roleText = (tenant['role'] as String? ?? 'ANGGOTA').toUpperCase();

                              return InkWell(
                                onTap: () {
                                  Navigator.pop(context);
                                  if (!isSelected) {
                                    _switchTenant(tenant['tenantId']);
                                  }
                                },
                                borderRadius: BorderRadius.circular(20.r),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppTheme.primaryColor.withOpacity(isDark ? 0.22 : 0.08)
                                        : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                    borderRadius: BorderRadius.circular(20.r),
                                    border: Border.all(
                                      color: isSelected
                                          ? AppTheme.primaryColor
                                          : (isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade200),
                                      width: isSelected ? 2.0 : 1.0,
                                    ),
                                    boxShadow: [
                                      BoxShadow(
                                        color: isSelected
                                            ? AppTheme.primaryColor.withOpacity(0.15)
                                            : Colors.black.withOpacity(0.03),
                                        blurRadius: 12,
                                        offset: const Offset(0, 4),
                                      ),
                                    ],
                                  ),
                                  child: Row(
                                    children: [
                                      // Purple Icon Container with Subtle Gradient
                                      Container(
                                        width: 48.r,
                                        height: 48.r,
                                        decoration: BoxDecoration(
                                          gradient: LinearGradient(
                                            colors: isSelected
                                                ? [AppTheme.primaryColor, const Color(0xFF4338CA)]
                                                : [const Color(0xFF6366F1).withOpacity(0.8), AppTheme.primaryColor],
                                            begin: Alignment.topLeft,
                                            end: Alignment.bottomRight,
                                          ),
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppTheme.primaryColor.withOpacity(0.3),
                                              blurRadius: 10,
                                              offset: const Offset(0, 4),
                                            ),
                                          ],
                                        ),
                                        child: Icon(Icons.groups_rounded, color: Colors.white, size: 24.sp),
                                      ),
                                      SizedBox(width: 14.w),

                                      // Group Name & Role Pill
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tenant['tenantName'] ?? 'Paguyuban',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 15.5.sp,
                                                fontWeight: FontWeight.bold,
                                                color: isDark ? Colors.white : const Color(0xFF0F172A),
                                                letterSpacing: -0.2,
                                              ),
                                            ),
                                            SizedBox(height: 6.h),
                                            Container(
                                              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 3.h),
                                              decoration: BoxDecoration(
                                                color: isSelected
                                                    ? AppTheme.primaryColor.withOpacity(0.18)
                                                    : (isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade100),
                                                borderRadius: BorderRadius.circular(10.r),
                                              ),
                                              child: Text(
                                                roleText,
                                                style: TextStyle(
                                                  fontSize: 10.5.sp,
                                                  fontWeight: FontWeight.w700,
                                                  color: isSelected ? AppTheme.primaryColor : Colors.grey[600],
                                                  letterSpacing: 0.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),

                                      // Checkmark icon badge if selected
                                      if (isSelected) ...[
                                        SizedBox(width: 8.w),
                                        Container(
                                          padding: EdgeInsets.all(6.w),
                                          decoration: BoxDecoration(
                                            gradient: const LinearGradient(
                                              colors: [Color(0xFF6366F1), Color(0xFF4F46E5)],
                                            ),
                                            shape: BoxShape.circle,
                                            boxShadow: [
                                              BoxShadow(
                                                color: AppTheme.primaryColor.withOpacity(0.4),
                                                blurRadius: 8,
                                                offset: const Offset(0, 2),
                                              ),
                                            ],
                                          ),
                                          child: Icon(Icons.check_rounded, color: Colors.white, size: 14.sp),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),

                  // Bottom Action Button: + Gabung Grup Baru (Gradient Button)
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 14.h, 20.w, MediaQuery.of(context).padding.bottom + 16.h),
                    child: Container(
                      width: double.infinity,
                      height: 52.h,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF6366F1), Color(0xFF4338CA)],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(18.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF4F46E5).withOpacity(0.4),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          context.push('/tenant-selection');
                        },
                        icon: Icon(Icons.add_rounded, size: 22.sp, color: Colors.white),
                        label: Text(
                          'Gabung Grup Baru',
                          style: TextStyle(
                            fontSize: 15.5.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.2,
                          ),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18.r),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              SizedBox(height: 16.h),
              Text(
                _debugStatus,
                style: TextStyle(color: Colors.grey, fontSize: 14.sp),
              ),
              if (_showLoadingActions) ...[
                SizedBox(height: 24.h),
                Text('Memuat data lama...', style: TextStyle(color: Colors.grey, fontSize: 14.sp)),
                SizedBox(height: 16.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                     ElevatedButton(
                      onPressed: () {
                         setState(() {
                           _showLoadingActions = false;
                           // Trigger forced reload
                           _loadTenantInfo(); 
                         });
                      },
                      child: const Text('Coba Lagi'),
                    ),
                    SizedBox(width: 12.w),
                    OutlinedButton(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                        if (mounted) context.go('/login');
                      },
                      child: const Text('Keluar (Logout)'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    }

    final isAdmin = _roleService?.isAdmin ?? false;

    return Scaffold(
      key: _scaffoldKey,
      body: RefreshIndicator(
        onRefresh: () async => setState(() {}),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 1. Top Header Banner with Purple Curved Gradient & Pill Switcher
              _buildTopHeaderBanner(),

              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 20.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Grid Menu Utama
                    _buildMenuGrid(),
                    SizedBox(height: 24.h),

                    // Unread Announcements / Pengumuman Belum Dibaca
                    _buildUnreadBroadcastsSection(),

                    // My Bills (Tagihan Saya - tanpa header judul)
                    _buildMyBillsSection(),

                    // Active Polls / Polling Aktif Section (tanpa header judul)
                    _buildActivePollsSection(),

                    // Arisan Card
                    _buildArisanCard(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopHeaderBanner() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final name = _currentUser?.name ?? 'Guyub';

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isDark
              ? [const Color(0xFF1E1B4B), const Color(0xFF312E81), const Color(0xFF4338CA)]
              : [const Color(0xFF4F46E5), const Color(0xFF6366F1), const Color(0xFF818CF8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.vertical(bottom: Radius.circular(28.r)),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF6366F1).withOpacity(0.35),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Stack(
        children: [
          // Background Decorative Ambient Circle 1
          Positioned(
            right: -30.w,
            top: -20.h,
            child: Container(
              width: 140.w,
              height: 140.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.08),
              ),
            ),
          ),
          // Background Decorative Ambient Circle 2
          Positioned(
            left: -40.w,
            bottom: -30.h,
            child: Container(
              width: 160.w,
              height: 160.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.05),
              ),
            ),
          ),

          // Main Header Content
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, MediaQuery.of(context).padding.top + 14.h, 20.w, 24.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Bar: Tenant Switcher (Centered / Slightly rounded box radius 14.r, profile icon removed)
                Center(
                  child: GestureDetector(
                    onTap: _showTenantSwitcherDialog,
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(14.r),
                        border: Border.all(color: Colors.white.withOpacity(0.35), width: 1.2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.1),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: EdgeInsets.all(4.w),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.2),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Icon(Icons.groups_rounded, color: Colors.white, size: 18.sp),
                          ),
                          SizedBox(width: 10.w),
                          Flexible(
                            child: Text(
                              _tenantName ?? 'Paguyuban',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.2,
                              ),
                            ),
                          ),
                          if (TenantService.instance.isPremiumActive) ...[
                            SizedBox(width: 6.w),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                              decoration: BoxDecoration(
                                gradient: const LinearGradient(
                                  colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                                ),
                                borderRadius: BorderRadius.circular(6.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.amber.withOpacity(0.4),
                                    blurRadius: 4,
                                    offset: const Offset(0, 1),
                                  ),
                                ],
                              ),
                              child: Text(
                                'PRO',
                                style: TextStyle(
                                  fontSize: 9.sp,
                                  fontWeight: FontWeight.w900,
                                  color: Colors.white,
                                  letterSpacing: 0.5,
                                ),
                              ),
                            ),
                          ],
                          SizedBox(width: 8.w),
                          Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white.withOpacity(0.9), size: 20.sp),
                        ],
                      ),
                    ),
                  ),
                ),
                SizedBox(height: 22.h),

                // Greeting & Subtitle with Enhanced Typography & Accent Color
                RichText(
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 24.sp,
                      fontWeight: FontWeight.w800,
                      color: Colors.white,
                      letterSpacing: -0.4,
                      fontFamily: Theme.of(context).textTheme.bodyLarge?.fontFamily,
                    ),
                    children: [
                      const TextSpan(text: 'Halo, '),
                      TextSpan(
                        text: '$name!',
                        style: const TextStyle(
                          color: Color(0xFFC7D2FE), // Soft Indigo Accent
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 6.h),
                Row(
                  children: [
                    Text(
                      'Semoga harimu menyenangkan',
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.w400,
                        color: Colors.white.withOpacity(0.85),
                        letterSpacing: 0.1,
                      ),
                    ),
                    SizedBox(width: 4.w),
                    Text('👋', style: TextStyle(fontSize: 14.sp)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBalanceCard({bool showActions = true}) {
    if (_tenantId == null) return const SizedBox.shrink();

    final now = DateTime.now();
    final months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];

    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!),
      builder: (context, contribSnapshot) {
        return StreamBuilder<List<TransactionModel>>(
          stream: _firestoreService.getTransactionsStream(_tenantId!, limit: 500),
          builder: (context, txSnapshot) {
            double totalCashBalance = 0;
            double totalVirtualBalance = 0;
            
            if (contribSnapshot.hasData) {
              for (var c in contribSnapshot.data!) {
                if (c.status == ContributionStatus.paid) {
                  if (c.paymentMethod == PaymentMethod.manual) {
                    totalCashBalance += c.amount;
                  } else {
                    totalVirtualBalance += c.amount;
                  }
                }
              }
            }

            if (txSnapshot.hasData) {
              for (var tx in txSnapshot.data!) {
                if (tx.type == TransactionType.expense) {
                  totalCashBalance -= tx.amount;
                } else if (tx.type == TransactionType.deposit) {
                  totalCashBalance += tx.amount;
                }
              }
            }

            double totalBalance = totalCashBalance + totalVirtualBalance;

            return Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(24.w),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [AppTheme.primaryColor, AppTheme.primaryColor.withValues(alpha: 0.8)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24.r),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withValues(alpha: 0.3),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Total Saldo Grup',
                            style: TextStyle(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontSize: 14.sp,
                            ),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Text(
                              '${months[now.month - 1]} ${now.year}',
                              style: TextStyle(color: Colors.white, fontSize: 12.sp),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        currencyFormat.format(totalBalance),
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 36.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
                if (showActions) ...[
                  SizedBox(height: 16.h),
                  // Secondary Breakdown Cards
                  Row(
                    children: [
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: Theme.of(context).cardColor,
                            borderRadius: BorderRadius.circular(20.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Cash',
                                style: TextStyle(color: Colors.grey[600], fontSize: 12.sp),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                currencyFormat.format(totalCashBalance),
                                style: TextStyle(
                                  color: Theme.of(context).textTheme.bodyLarge?.color,
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: Colors.blue.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(color: Colors.blue.withValues(alpha: 0.1)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    'Virtual',
                                    style: TextStyle(color: Colors.blue[700], fontSize: 12.sp, fontWeight: FontWeight.w600),
                                  ),
                                  const Spacer(),
                                  Icon(Icons.auto_awesome, color: Colors.blue, size: 12.sp),
                                ],
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                currencyFormat.format(totalVirtualBalance),
                                style: TextStyle(
                                  color: Colors.blue[900],
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildActivePollsSection() {
    if (_tenantId == null) return const SizedBox.shrink();

    return StreamBuilder<List<PollModel>>(
      stream: _firestoreService.getPollsStream(_tenantId!),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final activePolls = snapshot.data!.where((p) => p.isActive && p.canVote).toList();
        if (activePolls.isEmpty) return const SizedBox.shrink();

        final isDark = Theme.of(context).brightness == Brightness.dark;
        final displayedPolls = activePolls.take(1).toList();
        final hasMore = activePolls.length > 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...displayedPolls.map((poll) {
              return Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => context.push('/polls/${poll.id}'),
                    borderRadius: BorderRadius.circular(20.r),
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade200,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: Colors.green.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6.w,
                                      height: 6.w,
                                      decoration: const BoxDecoration(
                                        color: Colors.green,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(width: 6.w),
                                    Text(
                                      'Sedang Berlangsung',
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.green,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const Spacer(),
                              Icon(
                                Icons.access_time_rounded,
                                size: 14.sp,
                                color: Colors.grey,
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                DateFormat('dd MMM, HH:mm').format(poll.deadline),
                                style: TextStyle(
                                  fontSize: 11.5.sp,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 10.h),
                          Text(
                            poll.title,
                            style: TextStyle(
                              fontSize: 15.5.sp,
                              fontWeight: FontWeight.bold,
                              letterSpacing: -0.2,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (poll.description != null && poll.description!.isNotEmpty) ...[
                            SizedBox(height: 4.h),
                            Text(
                              poll.description!,
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: isDark ? Colors.grey[400] : Colors.grey[600],
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                          SizedBox(height: 12.h),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              StreamBuilder<List<PollVote>>(
                                stream: _firestoreService.getPollVotesStream(_tenantId!, poll.id),
                                builder: (context, voteSnapshot) {
                                  final voteCount = voteSnapshot.data?.length ?? 0;
                                  return Row(
                                    children: [
                                      Icon(
                                        Icons.how_to_vote_outlined,
                                        size: 16.sp,
                                        color: AppTheme.primaryColor,
                                      ),
                                      SizedBox(width: 6.w),
                                      Text(
                                        '$voteCount Suara masuk',
                                        style: TextStyle(
                                          fontSize: 12.5.sp,
                                          fontWeight: FontWeight.w600,
                                          color: AppTheme.primaryColor,
                                        ),
                                      ),
                                    ],
                                  );
                                },
                              ),
                              Row(
                                children: [
                                  Text(
                                    'Ikuti Polling',
                                    style: TextStyle(
                                      fontSize: 12.5.sp,
                                      fontWeight: FontWeight.bold,
                                      color: AppTheme.primaryColor,
                                    ),
                                  ),
                                  SizedBox(width: 4.w),
                                  Icon(
                                    Icons.arrow_forward_ios_rounded,
                                    size: 12.sp,
                                    color: AppTheme.primaryColor,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }),
            if (hasMore)
              Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/polls'),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      side: BorderSide(color: AppTheme.primaryColor.withOpacity(0.4), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                    ),
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.primaryColor,
                      size: 20.sp,
                    ),
                    label: Text(
                      'Lihat Lebih Banyak (${activePolls.length - 1})',
                      style: TextStyle(
                        fontSize: 13.5.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildUnreadBroadcastsSection() {
    if (_tenantId == null) return const SizedBox.shrink();
    final memberId = _roleService?.linkedMemberId ?? FirebaseAuth.instance.currentUser?.uid;

    return StreamBuilder<List<BroadcastModel>>(
      stream: _firestoreService.getBroadcastsStream(_tenantId!),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final allBroadcasts = snapshot.data!;
        if (allBroadcasts.isEmpty) return const SizedBox.shrink();

        // Filter ONLY unread broadcasts for the active user
        final unreadBroadcasts = allBroadcasts.where((broadcast) {
          final isRead = memberId != null && broadcast.readBy.contains(memberId);
          return !isRead;
        }).toList();

        if (unreadBroadcasts.isEmpty) return const SizedBox.shrink();

        final dateFormat = DateFormat('dd MMM, HH:mm', 'id_ID');
        final tenantName = _tenantName ?? 'Guyub';

        final displayedBroadcasts = unreadBroadcasts.take(1).toList();
        final hasMore = unreadBroadcasts.length > 1;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ...displayedBroadcasts.map((broadcast) {
              final isRead = false; // Always false since we filtered for unread

              return Padding(
                padding: EdgeInsets.only(bottom: 16.h),
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFF3B82F6),
                        Color(0xFF6366F1),
                        Color(0xFF8B5CF6),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(24.r),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF6366F1).withValues(alpha: 0.35),
                        blurRadius: 20,
                        offset: const Offset(0, 10),
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: EdgeInsets.all(10.w),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.3),
                                width: 1,
                              ),
                            ),
                            child: Icon(
                              Icons.campaign_rounded,
                              color: Colors.white,
                              size: 20.sp,
                            ),
                          ),
                          SizedBox(width: 14.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  broadcast.title,
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                    letterSpacing: -0.2,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                SizedBox(height: 3.h),
                                Text(
                                  '${dateFormat.format(broadcast.createdAt)} • $tenantName',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.white.withValues(alpha: 0.8),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () async {
                                if (memberId != null && !isRead) {
                                  await _firestoreService.markBroadcastAsRead(_tenantId!, broadcast.id, memberId);
                                }
                              },
                              borderRadius: BorderRadius.circular(20.r),
                              child: Padding(
                                padding: EdgeInsets.all(4.w),
                                child: Icon(
                                  Icons.close_rounded,
                                  color: Colors.white.withValues(alpha: 0.85),
                                  size: 20.sp,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 14.h),
                      Text(
                        broadcast.body,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white.withValues(alpha: 0.95),
                          height: 1.35,
                        ),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 14.h),
                      Align(
                        alignment: Alignment.centerRight,
                        child: GestureDetector(
                          onTap: () => context.push('/broadcasts/${broadcast.id}'),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isRead ? Icons.check_circle_outline_rounded : Icons.mark_email_unread_outlined,
                                color: Colors.white.withValues(alpha: 0.9),
                                size: 16.sp,
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                isRead ? 'Sudah baca' : 'Buka Pengumuman',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.white.withValues(alpha: 0.9),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
            if (hasMore)
              Padding(
                padding: EdgeInsets.only(bottom: 12.h),
                child: SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => context.push('/broadcast'),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      side: BorderSide(color: AppTheme.primaryColor.withValues(alpha: 0.5), width: 1.5),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                    ),
                    icon: Icon(
                      Icons.keyboard_arrow_down_rounded,
                      color: AppTheme.primaryColor,
                      size: 20.sp,
                    ),
                    label: Text(
                      'Lihat Lebih Banyak',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _buildMyBillsSection() {
    if (_tenantId == null) return const SizedBox.shrink();
    final memberId = _roleService?.linkedMemberId;
    if (memberId == null) return const SizedBox.shrink();

    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        final bills = snapshot.data!
            .where((c) =>
                c.memberId == memberId &&
                (c.status == ContributionStatus.pending ||
                    c.status == ContributionStatus.late ||
                    c.status == ContributionStatus.rejected))
            .toList();

        if (bills.isEmpty) return const SizedBox.shrink();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 100.h,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: bills.length,
                itemBuilder: (context, index) {
                  final bill = bills[index];
                  Color statusColor = Colors.orange;
                  if (bill.status == ContributionStatus.late) statusColor = Colors.red;
                  if (bill.status == ContributionStatus.rejected) statusColor = Colors.deepOrange;

                  return Container(
                    width: 200.w,
                    margin: EdgeInsets.only(right: 12.w),
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: statusColor.withValues(alpha: 0.3)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                _formatPeriod(bill.periodDate),
                                style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                              ),
                              Text(
                                currencyFormat.format(bill.totalAmount),
                                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          onPressed: () {
                            if (_tenantId != null) {
                              context.push('/submit-payment/${bill.id}/$_tenantId');
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: statusColor,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(horizontal: 12.w),
                            minimumSize: Size(0, 32.h),
                          ),
                          child: Text('Bayar', style: TextStyle(fontSize: 12.sp)),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            SizedBox(height: 24.h),
          ],
        );
      },
    );
  }
}

class MenuItem {
  final String title;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  MenuItem({
    required this.title,
    required this.icon,
    required this.color,
    required this.onTap,
  });
}

extension on _DashboardPageState {

  void _showKasBottomSheet() {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final kasItems = [
      {
        'title': 'Dashboard Kas',
        'icon': Icons.grid_view_rounded,
        'color': const Color(0xFF60A5FA), // Light Blue
        'bgColor': const Color(0xFF1E3A8A).withOpacity(0.45),
        'borderColor': const Color(0xFF3B82F6).withOpacity(0.25),
        'onTap': () => context.push('/finance/dashboard'),
      },
      {
        'title': 'Iuran',
        'icon': Icons.payments_rounded,
        'color': const Color(0xFF4ADE80), // Light Green
        'bgColor': const Color(0xFF14532D).withOpacity(0.45),
        'borderColor': const Color(0xFF22C55E).withOpacity(0.25),
        'onTap': () => context.push('/contributions'),
      },
      {
        'title': 'Transaksi',
        'icon': Icons.receipt_long_rounded,
        'color': const Color(0xFFFBBF24), // Light Amber
        'bgColor': const Color(0xFF78350F).withOpacity(0.45),
        'borderColor': const Color(0xFFF59E0B).withOpacity(0.25),
        'onTap': () => context.push('/transactions'),
      },
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          clipBehavior: Clip.antiAlias,
          padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, MediaQuery.of(context).padding.bottom + 20.h),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFF111827), // Modern deep dark surface
            borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.55),
                blurRadius: 36,
                offset: const Offset(0, -10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Drag Handle Bar
              Center(
                child: Container(
                  width: 44.w,
                  height: 4.5.h,
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.25),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),

              // Header Row: Gradient Icon + Title + Perfect Centered Close Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF59E0B), Color(0xFFD97706)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14.r),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFF59E0B).withOpacity(0.35),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Icon(
                            Icons.account_balance_wallet_rounded,
                            color: Colors.white,
                            size: 22.sp,
                          ),
                        ),
                        SizedBox(width: 14.w),
                        Expanded(
                          child: Text(
                            'Kelola Kas',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: -0.3,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => Navigator.pop(context),
                      borderRadius: BorderRadius.circular(20.r),
                      child: Container(
                        padding: EdgeInsets.all(8.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.08),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close_rounded,
                          size: 18.sp,
                          color: Colors.white.withOpacity(0.7),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Container(
                height: 1.h,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.white.withOpacity(0.18),
                      Colors.white.withOpacity(0.04),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16.h),

              // Clean List of Items (No Sub-descriptions)
              Column(
                children: kasItems.map((item) {
                  return Padding(
                    padding: EdgeInsets.only(bottom: 12.h),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.04),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(
                          color: Colors.white.withOpacity(0.08),
                          width: 1,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            Navigator.pop(context);
                            (item['onTap'] as VoidCallback)();
                          },
                          borderRadius: BorderRadius.circular(20.r),
                          child: Padding(
                            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 14.w),
                            child: Row(
                              children: [
                                // Icon Badge
                                Container(
                                  width: 46.w,
                                  height: 46.w,
                                  decoration: BoxDecoration(
                                    color: item['bgColor'] as Color,
                                    borderRadius: BorderRadius.circular(14.r),
                                    border: Border.all(
                                      color: item['borderColor'] as Color,
                                      width: 1,
                                    ),
                                  ),
                                  child: Icon(
                                    item['icon'] as IconData,
                                    color: item['color'] as Color,
                                    size: 23.sp,
                                  ),
                                ),
                                SizedBox(width: 14.w),

                                // Title Only (No Sub-description)
                                Expanded(
                                  child: Text(
                                    item['title'] as String,
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.white,
                                      letterSpacing: 0.1,
                                    ),
                                  ),
                                ),

                                // Chevron Right Arrow Badge
                                Container(
                                  padding: EdgeInsets.all(6.w),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.06),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(
                                    Icons.chevron_right_rounded,
                                    color: Colors.white.withOpacity(0.6),
                                    size: 18.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),
              SizedBox(height: 4.h),
            ],
          ),
        );
      },
    );
  }

  Widget _buildMenuGrid() {
    final isAdmin = _roleService?.isAdmin ?? false;
    final menus = [
      MenuItem(
        title: 'SOS',
        icon: Icons.warning_amber_rounded,
        color: Colors.red,
        onTap: () => context.push('/emergency-alert'),
      ),
      MenuItem(
        title: 'Kas',
        icon: Icons.account_balance_wallet_rounded,
        color: Colors.green,
        onTap: () => _showKasBottomSheet(),
      ),
      MenuItem(
        title: 'Informasi',
        icon: Icons.campaign_rounded,
        color: Colors.cyan,
        onTap: () => context.push('/broadcast'),
      ),
      MenuItem(
        title: 'Polling',
        icon: Icons.how_to_vote_rounded,
        color: Colors.indigo,
        onTap: () => context.push('/polls'),
      ),
      MenuItem(
        title: 'Arisan',
        icon: Icons.card_giftcard_rounded,
        color: Colors.orange,
        onTap: () => context.push('/arisan'),
      ),
      MenuItem(
        title: 'Acara',
        icon: Icons.event_rounded,
        color: Colors.teal,
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fitur Acara akan segera hadir!'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        },
      ),
      MenuItem(
        title: 'Cashback',
        icon: Icons.card_membership_rounded,
        color: Colors.pink,
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fitur Cashback akan segera hadir!'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        },
      ),
      MenuItem(
        title: 'Lainnya',
        icon: Icons.grid_view_rounded,
        color: Colors.blueGrey,
        onTap: () => _showAllMenus(),
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 16.h,
        crossAxisSpacing: 16.w,
        childAspectRatio: 0.72,
      ),
      itemCount: menus.length,
      itemBuilder: (context, index) {
        final menu = menus[index];
        return GestureDetector(
          onTap: menu.onTap,
          child: Column(
            children: [
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: menu.color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Icon(menu.icon, color: menu.color, size: 24.sp),
              ),
              SizedBox(height: 8.h),
              Text(
                menu.title,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w500),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        );
      },
    );
  }

  void _showAllMenus() {
    final isAdmin = _roleService?.isAdmin ?? false;
    final allMenus = [
      MenuItem(
        title: 'SOS',
        icon: Icons.warning_amber_rounded,
        color: Colors.red,
        onTap: () => context.push('/emergency-alert'),
      ),
      MenuItem(
        title: 'Kas',
        icon: Icons.account_balance_wallet_rounded,
        color: Colors.green,
        onTap: () => _showKasBottomSheet(),
      ),
      MenuItem(
        title: 'Informasi',
        icon: Icons.campaign_rounded,
        color: Colors.cyan,
        onTap: () => context.push('/broadcast'),
      ),
      MenuItem(
        title: 'Polling',
        icon: Icons.how_to_vote_rounded,
        color: Colors.indigo,
        onTap: () => context.push('/polls'),
      ),
      MenuItem(
        title: 'Arisan',
        icon: Icons.card_giftcard_rounded,
        color: Colors.orange,
        onTap: () => context.push('/arisan'),
      ),
      MenuItem(
        title: 'Acara',
        icon: Icons.event_rounded,
        color: Colors.teal,
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fitur Acara akan segera hadir!'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        },
      ),
      MenuItem(
        title: 'Cashback',
        icon: Icons.card_membership_rounded,
        color: Colors.pink,
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Fitur Cashback akan segera hadir!'),
              behavior: SnackBarBehavior.floating,
              duration: Duration(seconds: 2),
            ),
          );
        },
      ),
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              'Semua Layanan',
              style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 24.h),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 4,
                mainAxisSpacing: 20.h,
                crossAxisSpacing: 16.w,
                childAspectRatio: 0.72,
              ),
              itemCount: allMenus.length,
              itemBuilder: (context, index) {
                final menu = allMenus[index];
                return GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    menu.onTap();
                  },
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: menu.color.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: Icon(menu.icon, color: menu.color, size: 24.sp),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        menu.title,
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                );
              },
            ),
            SizedBox(height: MediaQuery.of(context).padding.bottom + 16.h),
          ],
        ),
      ),
    );
  }

  Widget _buildStatsRow() {
    final isAdmin = _roleService?.isAdmin ?? false;
    final linkedMemberId = _roleService?.linkedMemberId;
    
    return StreamBuilder<List<MemberModel>>(
      stream: _firestoreService.getMembersStream(_tenantId!),
      builder: (context, memberSnapshot) {
        return StreamBuilder<List<ContributionModel>>(
          stream: _firestoreService.getContributionsStream(_tenantId!),
          builder: (context, contribSnapshot) {
            int memberCount = 0;
            int paidCount = 0;
            int pendingCount = 0;
            double totalOwed = 0;

            if (memberSnapshot.hasData) {
              memberCount = memberSnapshot.data!.where((m) => m.isActive).length;
            }
            if (contribSnapshot.hasData) {
              final contributions = contribSnapshot.data!;
              
              if (isAdmin) {
                // Admin sees global stats
                paidCount = contributions.where((c) => c.status == ContributionStatus.paid).length;
                pendingCount = contributions.where((c) => c.status != ContributionStatus.paid).length;
              } else if (linkedMemberId != null) {
                // Member sees personal stats
                final myContributions = contributions.where((c) => c.memberId == linkedMemberId).toList();
                paidCount = myContributions.where((c) => c.status == ContributionStatus.paid).length;
                pendingCount = myContributions.where((c) => c.status != ContributionStatus.paid).length;
                totalOwed = myContributions
                    .where((c) => c.status != ContributionStatus.paid)
                    .fold(0.0, (sum, c) => sum + c.totalAmount);
              }
            }

            if (isAdmin) {
              // Admin view - show global stats
              return Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.people_rounded,
                      iconColor: AppTheme.primaryColor,
                      label: 'Anggota',
                      value: '$memberCount',
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.check_circle_rounded,
                      iconColor: AppTheme.successColor,
                      label: 'Lunas',
                      value: '$paidCount',
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.warning_rounded,
                      iconColor: AppTheme.warningColor,
                      label: 'Tunggakan',
                      value: '$pendingCount',
                    ),
                  ),
                ],
              );
            } else {
              // Member view - show personal stats
              return Row(
                children: [
                  Expanded(
                    child: _StatCard(
                      icon: Icons.check_circle_rounded,
                      iconColor: AppTheme.successColor,
                      label: 'Lunas',
                      value: '$paidCount',
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.warning_rounded,
                      iconColor: pendingCount > 0 ? AppTheme.warningColor : AppTheme.successColor,
                      label: 'Belum Bayar',
                      value: '$pendingCount',
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.account_balance_wallet,
                      iconColor: totalOwed > 0 ? Colors.red : AppTheme.successColor,
                      label: 'Total Utang',
                      value: currencyFormat.format(totalOwed),
                      isSmallText: true,
                    ),
                  ),
                ],
              );
            }
          },
        );
      },
    );
  }

  Widget _buildArisanCard() {
    return StreamBuilder<List<ArisanModel>>(
      stream: _firestoreService.getArisanStream(_tenantId!),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Card(child: Padding(
            padding: EdgeInsets.all(16.w),
            child: const Center(child: CircularProgressIndicator()),
          ));
        }

        final activeArisan = snapshot.data?.where((a) => a.status == ArisanStatus.active).toList() ?? [];

        if (activeArisan.isEmpty) {
          return Card(
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Center(
                child: Text(
                  'Belum ada arisan aktif',
                  style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                ),
              ),
            ),
          );
        }

        final arisan = activeArisan.first;
        return Card(
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          arisan.name,
                          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'Putaran ke-${arisan.currentRound} dari ${arisan.totalMembers}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        'Aktif',
                        style: TextStyle(
                          color: AppTheme.successColor,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                LinearProgressIndicator(
                  value: arisan.rounds.length / arisan.totalMembers,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                  valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
                  borderRadius: BorderRadius.circular(10.r),
                  minHeight: 8.h,
                ),
                SizedBox(height: 12.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pot: ${currencyFormat.format(arisan.totalPot)}',
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${arisan.totalMembers} peserta',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecentContributions() {
    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!, status: ContributionStatus.paid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final contributions = (snapshot.data ?? []).take(5).toList();

        if (contributions.isEmpty) {
          return Card(
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Center(
                child: Text(
                  'Belum ada pembayaran',
                  style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                ),
              ),
            ),
          );
        }

        return Column(
          children: contributions.map((c) => _TransactionItem(
            name: c.memberName,
            type: _formatPeriod(c.periodDate),
            amount: currencyFormat.format(c.totalAmount),
            isCredit: true,
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => TransactionDetailDialog(transaction: {
                  'type': 'contribution',
                  'amount': c.totalAmount,
                  'date': c.paidAt ?? c.periodDate,
                  'name': c.memberName,
                  'description': _formatPeriod(c.periodDate),
                  'proofUrl': c.paymentProofUrl,
                  'details': 'Status: ${c.status == ContributionStatus.paid ? "Lunas" : "Pending"}',
                }),
              );
            },
          )).toList(),
        );
      },
    );
  }

  String _formatPeriod(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return 'Iuran ${months[date.month - 1]} ${date.year}';
  }

  void _showTransactionDialog(TransactionType type) {
    if (_tenantId != null && _currentUser != null) {
      showDialog(
        context: context,
        builder: (context) => TransactionInputDialog(
          tenantId: _tenantId!,
          userId: _currentUser!.id,
          initialType: type,
        ),
      );
    }
  }

  void _handleLogout() async {
    await FirebaseAuth.instance.signOut();
  }
}

class _BalanceInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amount;
  final Color color;

  const _BalanceInfo({required this.icon, required this.label, required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.2), shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 16.sp),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.sp)),
                Text(amount, style: TextStyle(color: Colors.white, fontSize: 13.sp, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;
  final bool isSmallText;

  const _StatCard({required this.icon, required this.iconColor, required this.label, required this.value, this.isSmallText = false});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 20.sp),
            ),
            SizedBox(height: 8.h),
            Text(value, style: TextStyle(fontSize: isSmallText ? 12.sp : 20.sp, fontWeight: FontWeight.bold)),
            Text(label, style: TextStyle(fontSize: 12.sp, color: Theme.of(context).textTheme.bodySmall?.color)),
          ],
        ),
      ),
    );
  }
}

class _TransactionItem extends StatelessWidget {
  final String name;
  final String type;
  final String amount;
  final bool isCredit;
  final VoidCallback? onTap;

  const _TransactionItem({
    required this.name, 
    required this.type, 
    required this.amount, 
    required this.isCredit,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        onTap: onTap,
        leading: CircleAvatar(
          backgroundColor: isCredit
              ? AppTheme.successColor.withValues(alpha: 0.1)
              : AppTheme.warningColor.withValues(alpha: 0.1),
          child: Icon(
            isCredit ? Icons.arrow_downward : Icons.arrow_upward,
            color: isCredit ? AppTheme.successColor : AppTheme.warningColor,
          ),
        ),
        title: Text(name, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.sp)),
        subtitle: Text(type, style: TextStyle(fontSize: 12.sp)),
        trailing: Text(
          '+$amount',
          style: TextStyle(
            color: AppTheme.successColor,
            fontWeight: FontWeight.w600,
            fontSize: 14.sp,
          ),
        ),
      ),
    );
  }
}
