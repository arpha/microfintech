import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PendingUsersPage extends StatefulWidget {
  const PendingUsersPage({super.key});

  @override
  State<PendingUsersPage> createState() => _PendingUsersPageState();
}

class _PendingUsersPageState extends State<PendingUsersPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;

  @override
  void initState() {
    super.initState();
    _loadTenantId();
  }

  Future<void> _loadTenantId() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final prefs = await SharedPreferences.getInstance();
      String? tenantId = prefs.getString('selected_tenant_id');
      
      tenantId ??= await _firestoreService.getUserTenantId(uid);
      
      if (mounted) {
        setState(() => _tenantId = tenantId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Check if current user is Ketua (only Ketua can approve members)
    final currentUser = UserService.instance.currentUser;
    final isKetua = currentUser?.isKetua ?? false;

    if (!isKetua) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
        appBar: AppBar(
          title: const Text('Persetujuan Anggota'),
          backgroundColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(
            icon: Icon(Icons.arrow_back_ios_new_rounded, color: isDark ? Colors.white : Colors.black87),
            onPressed: () => context.pop(),
          ),
        ),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: AppTheme.errorColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.lock_person_rounded, size: 64.sp, color: AppTheme.errorColor),
              ),
              SizedBox(height: 24.h),
              Text(
                'Akses Dibatasi',
                style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 40.w),
                child: Text(
                  'Mohon maaf, hanya Ketua Grup yang memiliki wewenang untuk menyetujui pendaftaran anggota baru.',
                  style: TextStyle(
                    fontSize: 14.sp, 
                    color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary, 
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
              SizedBox(height: 32.h),
              ElevatedButton(
                onPressed: () => context.pop(),
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 12.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: const Text('Kembali'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Persetujuan Anggota'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: Stack(
        children: [
          // Premium Header Background
          Container(
            height: 280.h,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.secondaryColor.withOpacity(0.9),
                ],
              ),
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(40.r),
                bottomRight: Radius.circular(40.r),
              ),
            ),
          ),
          
          // Decorative Shapes
          Positioned(
            top: -50.h,
            right: -30.w,
            child: Container(
              width: 180.w,
              height: 180.w,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.1),
              ),
            ),
          ),
          Positioned(
            top: 100.h,
            left: -20.w,
            child: Icon(
              Icons.how_to_reg_rounded,
              size: 140.sp,
              color: Colors.white.withOpacity(0.05),
            ),
          ),

          // Content
          Column(
            children: [
              SizedBox(height: 120.h),
              
              // Summary/Instruction
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  children: [
                    Text(
                      'Konfirmasi Anggota Baru',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'Tinjau pendaftaran yang masuk untuk memverifikasi keaslian data anggota grup.',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.8),
                        fontSize: 13.sp,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 32.h),

              Expanded(
                child: _tenantId == null 
                  ? const Center(child: CircularProgressIndicator(color: Colors.white))
                  : StreamBuilder<List<UserModel>>(
                        stream: _firestoreService.getPendingUsersStream(_tenantId!),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }

                          final pendingUsers = snapshot.data ?? [];

                          if (pendingUsers.isEmpty) {
                            return _buildEmptyState(isDark);
                          }

                          return ListView.builder(
                            padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
                            itemCount: pendingUsers.length,
                            itemBuilder: (context, index) {
                              final user = pendingUsers[index];
                              return _PendingUserCard(
                                user: user,
                                onApprove: () => _showApproveDialog(user),
                                onReject: () => _handleReject(user),
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: EdgeInsets.all(32.w),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100],
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.verified_user_rounded, 
              size: 80.sp, 
              color: isDark ? Colors.white24 : Colors.grey[300],
            ),
          ),
          SizedBox(height: 24.h),
          Text(
            'Semua Beres!',
            style: TextStyle(
              fontSize: 20.sp, 
              fontWeight: FontWeight.bold,
              color: isDark ? AppTheme.darkTextPrimary : AppTheme.lightTextPrimary,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            'Tidak ada pendaftaran yang perlu ditinjau.',
            style: TextStyle(
              fontSize: 14.sp, 
              color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
            ),
          ),
        ],
      ),
    );
  }

  void _showApproveDialog(UserModel user) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    // Fetch available members to link
    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final users = await _firestoreService.getUsersStream(_tenantId!).first;
    final tenant = await _firestoreService.getTenant(_tenantId!);
    final isPremium = tenant?.isPremiumActive ?? false;
    
    // Members who don't have a user specific link
    final unlinkedMembers = members.where((m) => m.linkedUserId == null).toList();
    
    // POTENTIAL HEADS: Only active members whose linked user is mandatory
    final mandatoryUserIds = users
        .where((u) => u.isApproved && u.contributionType == UserContributionType.mandatory)
        .map((u) => u.id)
        .toSet();
    final mandatoryMembers = members.where((m) => 
        m.isActive && m.linkedUserId != null && mandatoryUserIds.contains(m.linkedUserId)
    ).toList();

    // Potential duplicate check (by name)
    final potentialMatch = unlinkedMembers.where(
      (m) => m.name.toLowerCase().trim() == user.name.toLowerCase().trim()
    ).firstOrNull;

    String? selectedMemberId = potentialMatch?.id;
    bool createNew = selectedMemberId == null;
    
    // If no exact match, try partial match for UI hint only (don't auto-select)
    final partialMatch = potentialMatch ?? unlinkedMembers.where(
      (m) => m.name.toLowerCase().contains(user.name.toLowerCase()) || 
             user.name.toLowerCase().contains(m.name.toLowerCase())
    ).firstOrNull;

    if (!mounted) return;

    // Use the match for UI hints
    final activeMatch = partialMatch;

    // New Logic State
    UserContributionType selectedType = UserContributionType.mandatory;
    String? selectedHeadId;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(32.w),
            decoration: BoxDecoration(
              color: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
              borderRadius: BorderRadius.circular(32.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.2),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                   // Header
                  Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: AppTheme.successColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.person_add_rounded, color: AppTheme.successColor, size: 28.sp),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Konfirmasi Akun', 
                              style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold),
                            ),
                            Text(
                              user.name, 
                              style: TextStyle(fontSize: 13.sp, color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 24.h),

                  // Membership Type section
                  Text(
                    'TIPE KEANGGOTAAN',
                    style: TextStyle(
                      fontSize: 11.sp, 
                      fontWeight: FontWeight.bold, 
                      letterSpacing: 1,
                      color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  _buildSelectionTile(
                    title: 'Wajib Iuran',
                    subtitle: 'Anggota aktif yang membayar iuran rutin',
                    icon: Icons.account_balance_rounded,
                    isSelected: selectedType == UserContributionType.mandatory,
                    onTap: () => setDialogState(() => selectedType = UserContributionType.mandatory),
                    isDark: isDark,
                  ),
                  SizedBox(height: 8.h),
                  _buildSelectionTile(
                    title: 'Partisipan',
                    subtitle: 'Anggota yang tidak wajib membayar iuran',
                    icon: Icons.people_outline_rounded,
                    isSelected: selectedType == UserContributionType.voluntary,
                    onTap: () => setDialogState(() => selectedType = UserContributionType.voluntary),
                    isDark: isDark,
                  ),
                  
                  if (selectedType == UserContributionType.voluntary) ...[
                    SizedBox(height: 16.h),
                    DropdownButtonFormField<String>(
                      value: selectedHeadId,
                      isExpanded: true,
                      style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
                      decoration: InputDecoration(
                        labelText: 'Menginduk ke Anggota',
                        filled: true,
                        fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                      ),
                      items: mandatoryMembers.map((m) => DropdownMenuItem(
                        value: m.id,
                        child: Text(m.name, style: TextStyle(fontSize: 14.sp)),
                      )).toList(),
                      onChanged: (v) => setDialogState(() => selectedHeadId = v),
                    ),
                  ],

                  SizedBox(height: 24.h),
                  // Link Member section
                  Text(
                    'HUBUNGKAN DATA ANGGOTA',
                    style: TextStyle(
                      fontSize: 11.sp, 
                      fontWeight: FontWeight.bold, 
                      letterSpacing: 1,
                      color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  if (unlinkedMembers.isEmpty)
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.orange.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        'Akan dibuat data anggota baru secara otomatis.',
                        style: TextStyle(fontSize: 12.sp, color: Colors.orange[800], fontStyle: FontStyle.italic),
                      ),
                    )
                  else ...[
                    _buildSelectionTile(
                      title: 'Buat Anggota Baru',
                      subtitle: 'Tambahkan sebagai warga baru di sistem',
                      icon: Icons.person_add_alt_1_rounded,
                      isSelected: createNew,
                      onTap: () => setDialogState(() => createNew = true),
                      isDark: isDark,
                    ),
                    SizedBox(height: 8.h),
                    _buildSelectionTile(
                      title: 'Hubungkan Data Lama',
                      subtitle: 'Seseorang yang datanya sudah ada di grup',
                      icon: Icons.link_rounded,
                      isSelected: !createNew,
                      onTap: () => setDialogState(() => createNew = false),
                      isDark: isDark,
                      badgeText: activeMatch != null ? 'Ada Kecocokan!' : null,
                    ),
                    if (!createNew) ...[
                      SizedBox(height: 16.h),
                      DropdownButtonFormField<String>(
                        value: selectedMemberId,
                        isExpanded: true,
                        style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
                        decoration: InputDecoration(
                          labelText: 'Pilih Anggota',
                          filled: true,
                          fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
                          contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                        ),
                        items: unlinkedMembers.map((m) => DropdownMenuItem(
                          value: m.id,
                          child: Row(
                            children: [
                              Expanded(child: Text(m.name, style: TextStyle(fontSize: 14.sp))),
                              if (m.name.toLowerCase().contains(user.name.toLowerCase()))
                                Icon(Icons.check_circle_rounded, color: Colors.green, size: 16.sp),
                            ],
                          ),
                        )).toList(),
                        onChanged: (v) => setDialogState(() => selectedMemberId = v),
                      ),
                    ],
                  ],

                  SizedBox(height: 32.h),
                  // Actions
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 16.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          ),
                          child: Text('Batal', style: TextStyle(fontSize: 15.sp, color: Colors.grey[600])),
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: (createNew || selectedMemberId != null) 
                            ? () async {
                                Navigator.pop(context);
                                await _handleApprove(
                                  user, 
                                  memberId: createNew ? null : selectedMemberId, 
                                  createNew: createNew,
                                  contributionType: selectedType,
                                  householdHeadId: selectedHeadId,
                                );
                              }
                            : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppTheme.successColor,
                            padding: EdgeInsets.symmetric(vertical: 16.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                            elevation: 0,
                          ),
                          child: Text('Setujui', style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold, color: Colors.white)),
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

  Widget _buildSelectionTile({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isSelected,
    required VoidCallback onTap,
    required bool isDark,
    String? badgeText,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: isSelected 
              ? AppTheme.primaryColor.withOpacity(0.08) 
              : (isDark ? Colors.white.withOpacity(0.03) : Colors.grey[50]),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey[200]!),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon, 
              color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white38 : Colors.grey[400]),
              size: 24.sp,
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            title, 
                            style: TextStyle(
                              fontSize: 14.sp, 
                              fontWeight: FontWeight.bold,
                              color: isSelected ? AppTheme.primaryColor : (isDark ? AppTheme.darkTextPrimary : AppTheme.lightTextPrimary),
                              height: 1.3, // Better spacing for multi-line
                            ),
                          ),
                        ),
                        if (badgeText != null) ...[
                          SizedBox(width: 8.w),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              badgeText, 
                              style: TextStyle(fontSize: 9.sp, color: Colors.green[700], fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle, 
                    style: TextStyle(
                      fontSize: 11.sp, 
                      color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Icon(Icons.check_circle_rounded, color: AppTheme.primaryColor, size: 20.sp),
          ],
        ),
      ),
    );
  }

  Future<void> _handleApprove(
    UserModel user, {
    String? memberId, 
    required bool createNew,
    UserContributionType contributionType = UserContributionType.mandatory,
    String? householdHeadId,
  }) async {
    try {
      if (createNew) {
        final tenant = await _firestoreService.getTenant(_tenantId!);
        final members = await _firestoreService.getMembersStream(_tenantId!).first;
        final isPremium = tenant?.isPremiumActive ?? false;

        if (!isPremium && members.length >= 10) {
          if (mounted) {
            _showBatasAnggotaReachedDialog(
              context,
              'Grup versi Gratis dibatasi maksimal 10 anggota. Silakan upgrade ke paket Premium/Pro untuk menyetujui pendaftaran anggota baru.',
            );
          }
          return;
        }

        // Create new member and link
        final newMember = MemberModel(
          id: '',
          name: user.name,
          phone: user.phone,
          tenantId: _tenantId!,
          joinedAt: DateTime.now(),
        );
        final created = await _firestoreService.createMember(_tenantId!, newMember);
        await _firestoreService.approveUser(
          _tenantId!, 
          user.id, 
          linkToMemberId: created.id,
          contributionType: contributionType,
          householdHeadId: householdHeadId,
        );
      } else if (memberId != null) {
        // Link to existing member
        await _firestoreService.approveUser(
          _tenantId!, 
          user.id, 
          linkToMemberId: memberId,
          contributionType: contributionType,
          householdHeadId: householdHeadId,
        );
      } else {
        await _firestoreService.approveUser(
          _tenantId!, 
          user.id,
          contributionType: contributionType,
          householdHeadId: householdHeadId,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${user.email} disetujui'), backgroundColor: AppTheme.successColor),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _handleReject(UserModel user) async {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          padding: EdgeInsets.all(32.w),
          decoration: BoxDecoration(
            color: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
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
              // Warn Header Icon
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: AppTheme.errorColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_remove_rounded,
                  color: AppTheme.errorColor,
                  size: 40.sp,
                ),
              ),
              SizedBox(height: 24.h),
              
              Text(
                'Tolak Pendaftaran?',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? AppTheme.darkTextPrimary : AppTheme.lightTextPrimary,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 12.h),
              
              Text(
                'Pendaftaran akun atas nama ${user.name} (${user.email}) akan ditolak dari grup ini.',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 32.h),
              
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                      ),
                      child: Text(
                        'Batal',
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
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.errorColor,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                      ),
                      child: Text(
                        'Tolak',
                        style: TextStyle(
                          fontSize: 15.sp,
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
      ),
    );

    if (confirm == true) {
      try {
        await _firestoreService.rejectUser(_tenantId!, user.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Pendaftaran telah ditolak'),
              backgroundColor: AppTheme.errorColor,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            ),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }

  void _showBatasAnggotaReachedDialog(BuildContext context, String message) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 20.w),
        child: Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.5 : 0.15),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(28.r),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Top Banner Gradient
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: 24.h),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.amber.shade600, Colors.orange.shade800],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.workspace_premium_rounded,
                          color: Colors.white,
                          size: 44.sp,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'Batas Anggota Tercapai',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                
                // Content Info
                Padding(
                  padding: EdgeInsets.fromLTRB(24.w, 24.h, 24.w, 16.h),
                  child: Column(
                    children: [
                      Text(
                        message,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: isDark ? Colors.white70 : Colors.black87,
                          height: 1.5,
                        ),
                      ),
                      SizedBox(height: 24.h),
                      
                      // Benefit Items
                      _buildFeatureItem(Icons.groups_rounded, 'Anggota Tanpa Batas (Bebas Limit 10 Orang)', isDark),
                      _buildFeatureItem(Icons.verified_rounded, 'Lencana PRO di Profil & Dashboard', isDark),
                      _buildFeatureItem(Icons.ads_click_rounded, 'Bebas Iklan Selamanya', isDark),
                    ],
                  ),
                ),
                
                // Action Buttons
                Padding(
                  padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.h),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                            side: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
                          ),
                          child: Text(
                            'Nanti Saja',
                            style: TextStyle(
                              color: isDark ? Colors.white70 : Colors.grey.shade700,
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.amber.shade600, Colors.orange.shade800],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.orange.withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              GoRouter.of(context).push('/tenant-settings');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              shadowColor: Colors.transparent,
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                            ),
                            child: Text(
                              'Upgrade Pro',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.sp,
                              ),
                            ),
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
      ),
    );
  }

  Widget _buildFeatureItem(IconData icon, String label, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        children: [
          Icon(icon, color: Colors.amber.shade700, size: 20.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
                color: isDark ? Colors.white60 : Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PendingUserCard extends StatelessWidget {
  final UserModel user;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PendingUserCard({required this.user, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[200]!),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: Column(
          children: [
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 52.w,
                        height: 52.w,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Center(
                          child: Icon(Icons.person_add_rounded, color: AppTheme.primaryColor, size: 24.sp),
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              user.name, 
                              style: TextStyle(
                                fontWeight: FontWeight.bold, 
                                fontSize: 16.sp,
                                color: isDark ? AppTheme.darkTextPrimary : AppTheme.lightTextPrimary,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              user.email, 
                              style: TextStyle(
                                fontSize: 13.sp, 
                                color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: Colors.amber.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                        child: Text(
                          'Pending', 
                          style: TextStyle(
                            fontSize: 11.sp, 
                            color: Colors.amber[700], 
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey[50],
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    child: Column(
                      children: [
                        _infoItem(Icons.phone_android_rounded, 'Nomor Whatsapp', user.phone ?? '-', isDark),
                        SizedBox(height: 12.h),
                        _infoItem(Icons.calendar_today_rounded, 'Tgl. Daftar', _formatDate(user.createdAt), isDark),
                      ],
                    ),
                  ),
                  if (user.requestNote != null && user.requestNote!.isNotEmpty) ...[
                    SizedBox(height: 16.h),
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: AppTheme.primaryColor.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: AppTheme.primaryColor.withOpacity(0.1)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.notes_rounded, size: 16.sp, color: AppTheme.primaryColor),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              user.requestNote!,
                              style: TextStyle(
                                fontSize: 12.sp, 
                                fontStyle: FontStyle.italic,
                                color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            
            // Rejection and Approval Buttons
            Container(
              decoration: BoxDecoration(
                border: Border(top: BorderSide(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100]!)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onReject,
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          child: Center(
                            child: Text(
                              'Tolak',
                              style: TextStyle(
                                color: AppTheme.errorColor, 
                                fontWeight: FontWeight.bold,
                                fontSize: 14.sp,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  Container(width: 1.w, height: 32.h, color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[100]),
                  Expanded(
                    child: Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: onApprove,
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          child: Center(
                            child: Text(
                              'Setujui',
                              style: TextStyle(
                                color: AppTheme.successColor, 
                                fontWeight: FontWeight.bold,
                                fontSize: 14.sp,
                              ),
                            ),
                          ),
                        ),
                      ),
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

  Widget _infoItem(IconData icon, String label, String value, bool isDark) {
    return Row(
      children: [
        Icon(icon, size: 16.sp, color: isDark ? Colors.white38 : Colors.grey[400]),
        SizedBox(width: 12.w),
        Text(
          label, 
          style: TextStyle(
            fontSize: 12.sp, 
            color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
          ),
        ),
        const Spacer(),
        Text(
          value, 
          style: TextStyle(
            fontSize: 13.sp, 
            fontWeight: FontWeight.w600,
            color: isDark ? AppTheme.darkTextPrimary : AppTheme.lightTextPrimary,
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

