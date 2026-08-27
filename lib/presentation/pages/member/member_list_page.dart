import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'package:go_router/go_router.dart';

class MemberListPage extends StatefulWidget {
  const MemberListPage({super.key});

  @override
  State<MemberListPage> createState() => _MemberListPageState();
}

class _MemberListPageState extends State<MemberListPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;
  String _searchQuery = '';
  RoleService? _roleService;

  @override
  void initState() {
    super.initState();
    _loadTenantId();
    UserService.instance.addListener(_onUserChanged);
    _onUserChanged();
  }

  @override
  void dispose() {
    UserService.instance.removeListener(_onUserChanged);
    super.dispose();
  }

  void _onUserChanged() {
    if (!mounted) return;
    final currentUser = UserService.instance.currentUser;
    if (currentUser != null) {
      setState(() => _roleService = RoleService(currentUser));
    }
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

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Daftar Anggota'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Background Header Gradient
          Container(
            height: 200.h,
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
                  bottom: 30.h,
                  left: -30.w,
                  child: Container(
                    width: 120.w,
                    height: 120.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Column(
            children: [
              SizedBox(height: 100.h), // Offset for AppBar
              
              // Custom Integrated Search
              Container(
                margin: EdgeInsets.symmetric(horizontal: 16.w),
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: isDark ? Colors.grey[900]?.withValues(alpha: 0.8) : Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(24.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.1),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                  child: TextField(
                    onChanged: (value) => setState(() => _searchQuery = value),
                    style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                    decoration: InputDecoration(
                      hintText: 'Cari nama atau whatsapp anggota...',
                      prefixIcon: Icon(Icons.search_rounded, color: AppTheme.primaryColor),
                      border: InputBorder.none,
                      hintStyle: TextStyle(fontSize: 14.sp, color: isDark ? Colors.grey[500] : Colors.grey[400]),
                    ),
                  ),
                ),
              ),

              Expanded(
                child: _tenantId == null
                    ? _buildShimmerLoading()
                    : StreamBuilder<List<MemberModel>>(
                        stream: _firestoreService.getMembersStream(_tenantId!),
                        builder: (context, memberSnapshot) {
                          if (memberSnapshot.connectionState == ConnectionState.waiting) {
                            return _buildShimmerLoading();
                          }

                          if (memberSnapshot.hasError) {
                            return Center(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.error_outline_rounded, color: Colors.red, size: 48.sp),
                                  SizedBox(height: 16.h),
                                  Text('Gagal memuat data', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
                                  SizedBox(height: 24.h),
                                  ElevatedButton(
                                    onPressed: () => setState(() {}),
                                    child: const Text('Coba Lagi'),
                                  ),
                                ],
                              ),
                            );
                          }

                          return StreamBuilder<List<UserModel>>(
                            stream: _firestoreService.getUsersStream(_tenantId!),
                            builder: (context, userSnapshot) {
                              final users = userSnapshot.data ?? [];
                              final userMap = {for (var u in users) u.id: u};

                              final members = (memberSnapshot.data ?? []).toList();
                              members.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

                              final filteredMembers = _searchQuery.isEmpty
                                  ? members
                                  : members.where((m) =>
                                      m.name.toLowerCase().contains(_searchQuery.toLowerCase()) ||
                                      (m.phone?.contains(_searchQuery) ?? false)
                                    ).toList();

                              if (filteredMembers.isEmpty) {
                                return _buildEmptyState();
                              }

                              return ListView.builder(
                                padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 80.h),
                                itemCount: filteredMembers.length,
                                itemBuilder: (context, index) {
                                  final member = filteredMembers[index];
                                  final linkedUser = member.linkedUserId != null ? userMap[member.linkedUserId] : null;

                                  return _MemberCard(
                                    member: member,
                                    linkedUser: linkedUser,
                                    canEdit: _roleService?.canEditMembers ?? false,
                                    canDelete: (_roleService?.canDeleteMembers ?? false) && !(linkedUser?.isKetua ?? false),
                                    onTap: () => _showMemberDetail(member, linkedUser: linkedUser),
                                    onEdit: () => _showEditMemberDialog(member, linkedUser: linkedUser),
                                    onDelete: () => _confirmDelete(member, linkedUser: linkedUser),
                                  );
                                },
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
      floatingActionButton: (_roleService?.canAddMembers ?? false)
          ? FloatingActionButton(
              onPressed: () => _showAddMemberDialog(),
              backgroundColor: AppTheme.primaryColor,
              foregroundColor: Colors.white,
              child: const Icon(Icons.person_add_rounded),
            )
          : null,
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: SingleChildScrollView(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: EdgeInsets.all(32.w),
              decoration: BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.02),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Icon(
                _searchQuery.isEmpty ? Icons.people_outline_rounded : Icons.search_off_rounded,
                size: 64.sp,
                color: AppTheme.primaryColor.withValues(alpha: 0.2),
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              _searchQuery.isEmpty ? 'Belum ada anggota' : 'Tidak ditemukan',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: Theme.of(context).brightness == Brightness.dark
                    ? Colors.white
                    : const Color(0xFF1E293B),
              ),
            ),
            SizedBox(height: 8.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 40.w),
              child: Text(
                _searchQuery.isEmpty 
                    ? 'Anggota grup Anda akan muncul di sini. Tap tombol + untuk menambah baru.'
                    : 'Coba kata kunci lain atau periksa ejaan nama anggota.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[500],
                  height: 1.5,
                ),
              ),
            ),
            if (_searchQuery.isNotEmpty) ...[
              SizedBox(height: 24.h),
              TextButton(
                onPressed: () => setState(() => _searchQuery = ''),
                child: const Text('Reset Pencarian'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  void _showAddMemberDialog() async {
    final nameController = TextEditingController();
    final phoneController = TextEditingController();
    final addressController = TextEditingController();
    final customAmountController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    
    MemberContributionType selectedType = MemberContributionType.mandatory;
    String? selectedHeadId;

    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final tenant = await _firestoreService.getTenant(_tenantId!);
    final isPremium = tenant?.isPremiumActive ?? false;

    if (!isPremium && members.length >= 10) {
      if (!mounted) return;
      _showBatasAnggotaReachedDialog(
        context,
        'Grup versi Gratis dibatasi maksimal 10 anggota. Silakan upgrade ke paket Premium/Pro untuk menambah anggota tanpa batas.',
      );
      return;
    }

    final users = await _firestoreService.getUsersStream(_tenantId!).first;
    final mandatoryUserIds = users
        .where((u) => u.isApproved && u.contributionType == UserContributionType.mandatory)
        .map((u) => u.id)
        .toSet();
    
    final mandatoryMembers = members.where((m) => 
        m.isActive && (
          (m.linkedUserId != null && mandatoryUserIds.contains(m.linkedUserId)) ||
          (m.linkedUserId == null && m.contributionType == MemberContributionType.mandatory)
        )
    ).toList();

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
          child: Container(
            padding: EdgeInsets.all(24.w),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          child: Icon(Icons.person_add_rounded, color: AppTheme.primaryColor, size: 28.sp),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Tambah Anggota', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
                              Text('Masukkan detail anggota baru', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    SizedBox(height: 24.h),

                    // Inputs
                    _buildDialogTextField(
                      controller: nameController,
                      label: 'Nama Lengkap',
                      icon: Icons.person_outline_rounded,
                      validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                    ),
                    SizedBox(height: 16.h),
                    _buildDialogTextField(
                      controller: phoneController,
                      label: 'Nomor Whatsapp',
                      icon: Icons.phone_android_rounded,
                      keyboardType: TextInputType.phone,
                      validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                    ),
                    SizedBox(height: 16.h),
                    
                    DropdownButtonFormField<MemberContributionType>(
                      value: selectedType,
                      decoration: _buildDialogInputDecoration('Status Iuran', Icons.assignment_outlined),
                      items: MemberContributionType.values.map((type) => DropdownMenuItem(
                        value: type,
                        child: Text(type == MemberContributionType.mandatory ? 'Wajib Iuran' : 'Tidak Wajib Iuran'),
                      )).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() {
                            selectedType = v;
                            if (v == MemberContributionType.mandatory) selectedHeadId = null;
                          });
                        }
                      },
                    ),
                    
                    if (selectedType == MemberContributionType.voluntary) ...[
                      SizedBox(height: 16.h),
                      DropdownButtonFormField<String>(
                        value: selectedHeadId,
                        isExpanded: true,
                        decoration: _buildDialogInputDecoration('Menginduk ke Siapa?', Icons.family_restroom_rounded),
                        items: mandatoryMembers.map((m) => DropdownMenuItem(
                          value: m.id,
                          child: Text(m.name, overflow: TextOverflow.ellipsis),
                        )).toList(),
                        validator: (v) => selectedType == MemberContributionType.voluntary && v == null ? 'Pilih kepala keluarga' : null,
                        onChanged: (v) => setDialogState(() => selectedHeadId = v),
                      ),
                    ],

                    SizedBox(height: 16.h),
                    _buildDialogTextField(
                      controller: addressController,
                      label: 'Alamat (Opsional)',
                      icon: Icons.location_on_outlined,
                      maxLines: 2,
                    ),
                    SizedBox(height: 16.h),
                    _buildDialogTextField(
                      controller: customAmountController,
                      label: 'Nominal Khusus (Opsional)',
                      icon: Icons.payments_outlined,
                      keyboardType: TextInputType.number,
                      helperText: 'Kosongkan untuk nominal standar',
                    ),
                    
                    SizedBox(height: 32.h),

                    // Actions
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isLoading
                            ? null
                            : () async {
                                if (formKey.currentState!.validate()) {
                                  setDialogState(() => isLoading = true);
                                  try {
                                    final member = MemberModel(
                                      id: '',
                                      tenantId: _tenantId!,
                                      name: nameController.text.trim(),
                                      phone: phoneController.text.trim(),
                                      address: addressController.text.trim().isNotEmpty ? addressController.text.trim() : null,
                                      joinedAt: DateTime.now(),
                                      isActive: true,
                                      customContributionAmount: customAmountController.text.trim().isNotEmpty ? double.tryParse(customAmountController.text.trim()) : null,
                                      contributionType: selectedType,
                                      headMemberId: selectedHeadId,
                                    );
                                    
                                    await _firestoreService.createMember(_tenantId!, member);
                                    if (mounted) {
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Anggota berhasil ditambahkan')));
                                    }
                                  } catch (e) {
                                    setDialogState(() => isLoading = false);
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          elevation: 0,
                        ),
                        child: isLoading
                            ? SizedBox(width: 20.w, height: 20.w, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Simpan Anggota', style: TextStyle(fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showEditMemberDialog(MemberModel member, {UserModel? linkedUser}) async {
    final nameController = TextEditingController(text: member.name);
    final phoneController = TextEditingController(text: member.phone);
    final addressController = TextEditingController(text: member.address ?? '');
    final customAmountController = TextEditingController(text: member.customContributionAmount?.toStringAsFixed(0) ?? '');
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    bool isActive = member.isActive;
    
    MemberContributionType selectedType = linkedUser != null
        ? (linkedUser.contributionType == UserContributionType.voluntary ? MemberContributionType.voluntary : MemberContributionType.mandatory)
        : member.contributionType;
        
    String? selectedHeadId = linkedUser != null ? linkedUser.householdHeadId : member.headMemberId;

    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final users = await _firestoreService.getUsersStream(_tenantId!).first;
    final mandatoryUserIds = users.where((u) => u.isApproved && u.contributionType == UserContributionType.mandatory).map((u) => u.id).toSet();
    
    final mandatoryMembers = members.where((m) => m.isActive && m.id != member.id && ((m.linkedUserId != null && mandatoryUserIds.contains(m.linkedUserId)) || (m.linkedUserId == null && m.contributionType == MemberContributionType.mandatory))).toList();

    if (selectedHeadId != null) {
      if (!mandatoryMembers.any((m) => m.id == selectedHeadId)) {
        final currentHeadMember = members.where((m) => m.id == selectedHeadId).firstOrNull;
        if (currentHeadMember != null) mandatoryMembers.add(currentHeadMember);
        else selectedHeadId = null;
      }
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
          child: Container(
            padding: EdgeInsets.all(24.w),
            child: Form(
              key: formKey,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // Header
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.orange.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          child: Icon(Icons.mode_edit_outline_rounded, color: Colors.orange, size: 28.sp),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Edit Anggota', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
                              Text('Perbarui informasi anggota', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    SizedBox(height: 24.h),

                    _buildDialogTextField(
                      controller: nameController,
                      label: 'Nama Lengkap',
                      icon: Icons.person_outline_rounded,
                      validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                    ),
                    SizedBox(height: 16.h),
                    _buildDialogTextField(
                      controller: phoneController,
                      label: 'Nomor Whatsapp',
                      icon: Icons.phone_android_rounded,
                      keyboardType: TextInputType.phone,
                      validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                    ),
                    SizedBox(height: 16.h),

                    DropdownButtonFormField<MemberContributionType>(
                      value: selectedType,
                      decoration: _buildDialogInputDecoration('Status Iuran', Icons.assignment_outlined),
                      items: MemberContributionType.values.map((type) => DropdownMenuItem(
                        value: type,
                        child: Text(type == MemberContributionType.mandatory ? 'Wajib Iuran' : 'Tidak Wajib Iuran'),
                      )).toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setDialogState(() {
                            selectedType = v;
                            if (v == MemberContributionType.mandatory) selectedHeadId = null;
                          });
                        }
                      },
                    ),
                    
                    if (selectedType == MemberContributionType.voluntary) ...[
                      SizedBox(height: 16.h),
                      DropdownButtonFormField<String>(
                        value: selectedHeadId,
                        isExpanded: true,
                        decoration: _buildDialogInputDecoration('Menginduk ke Siapa?', Icons.family_restroom_rounded),
                        items: mandatoryMembers.map((m) => DropdownMenuItem(
                          value: m.id,
                          child: Text(m.name, overflow: TextOverflow.ellipsis),
                        )).toList(),
                        onChanged: (v) => setDialogState(() => selectedHeadId = v),
                      ),
                    ],

                    SizedBox(height: 16.h),
                    _buildDialogTextField(
                      controller: addressController,
                      label: 'Alamat (Opsional)',
                      icon: Icons.location_on_outlined,
                      maxLines: 2,
                    ),
                    SizedBox(height: 16.h),
                    _buildDialogTextField(
                      controller: customAmountController,
                      label: 'Nominal Khusus (Opsional)',
                      icon: Icons.payments_outlined,
                      keyboardType: TextInputType.number,
                    ),

                    SizedBox(height: 16.h),
                    SwitchListTile(
                      title: const Text('Status Aktif'),
                      subtitle: Text(isActive ? 'Anggota Aktif' : 'Non-Aktif/Pindah'),
                      value: isActive,
                      activeColor: AppTheme.successColor,
                      onChanged: (v) => setDialogState(() => isActive = v),
                      contentPadding: EdgeInsets.zero,
                    ),
                    
                    SizedBox(height: 24.h),

                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        onPressed: isLoading
                            ? null
                            : () async {
                                if (formKey.currentState!.validate()) {
                                  setDialogState(() => isLoading = true);
                                  try {
                                    final updatedMember = member.copyWith(
                                      name: nameController.text.trim(),
                                      phone: phoneController.text.trim(),
                                      address: addressController.text.trim().isNotEmpty ? addressController.text.trim() : null,
                                      isActive: isActive,
                                      customContributionAmount: customAmountController.text.trim().isNotEmpty ? double.tryParse(customAmountController.text.trim()) : null,
                                      contributionType: selectedType,
                                      headMemberId: selectedHeadId,
                                    );
                                    
                                    await _firestoreService.updateMember(_tenantId!, updatedMember);
                                    
                                    // If linked user exists, sync activation status
                                    if (linkedUser != null) {
                                      await _firestoreService.updateUser(_tenantId!, linkedUser.id, {
                                        'isActive': isActive,
                                      });
                                    }

                                    if (mounted) {
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Anggota berhasil diperbarui')));
                                    }
                                  } catch (e) {
                                    setDialogState(() => isLoading = false);
                                    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
                                  }
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                        ),
                        child: isLoading
                            ? SizedBox(width: 20.w, height: 20.w, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                            : const Text('Simpan Perubahan', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  void _showMemberDetail(MemberModel member, {UserModel? linkedUser}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final isDarkDetail = Theme.of(context).brightness == Brightness.dark;
        return Container(
          decoration: BoxDecoration(
            color: isDarkDetail ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
          ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 12.h),
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
            SizedBox(height: 24.h),
            
            // Header Info
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Row(
                children: [
                  Hero(
                    tag: 'member_photo_${member.id}',
                    child: Container(
                      width: 80.w,
                      height: 80.w,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            blurRadius: 20,
                            offset: const Offset(0, 10),
                          ),
                        ],
                        border: Border.all(color: Colors.white, width: 3),
                      ),
                      child: member.photoUrl != null 
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(40.r),
                        child: CustomNetworkImage(
                          imageUrl: member.photoUrl!,
                          isCircle: true,
                        ),
                          )
                        : Center(
                            child: Text(
                              member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                              style: TextStyle(fontSize: 32.sp, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                            ),
                          ),
                    ),
                  ),
                  SizedBox(width: 20.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          member.name,
                          style: TextStyle(
                            fontSize: 22.sp, 
                            fontWeight: FontWeight.bold, 
                            color: Theme.of(context).brightness == Brightness.dark
                                ? Colors.white
                                : const Color(0xFF1E293B),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: member.isActive ? AppTheme.successColor.withValues(alpha: 0.1) : Colors.grey.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            member.isActive ? 'ANGGOTA AKTIF' : 'NON-AKTIF',
                            style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: member.isActive ? AppTheme.successColor : Colors.grey),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            
            SizedBox(height: 32.h),
            
            // Info Cards
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Theme.of(context).brightness == Brightness.dark 
                      ? const Color(0xFF1E293B) 
                      : Colors.white,
                  borderRadius: BorderRadius.circular(24.r),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withValues(alpha: 0.02), blurRadius: 15, offset: const Offset(0, 5)),
                  ],
                ),
                child: Column(
                  children: [
                    _DetailRow(icon: Icons.phone_rounded, label: 'Nomor Whatsapp', value: member.phone ?? '-', color: Colors.blue),
                    Divider(height: 24.h, color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[800] : Colors.grey[100]),
                    _DetailRow(icon: Icons.location_on_rounded, label: 'Alamat', value: member.address ?? '-', color: Colors.red),
                    Divider(height: 24.h, color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[800] : Colors.grey[100]),
                    _DetailRow(icon: Icons.calendar_today_rounded, label: 'Bergabung', value: _formatDate(member.joinedAt), color: Colors.orange),
                    Divider(height: 24.h, color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[800] : Colors.grey[100]),
                    _DetailRow(
                      icon: Icons.assignment_rounded, 
                      label: 'Status Iuran', 
                      value: member.isParticipant ? 'Tidak Wajib Iuran' : 'Wajib Iuran',
                      color: Colors.teal,
                    ),
                  ],
                ),
              ),
            ),
            
            SizedBox(height: 32.h),
            
            // Actions
            Padding(
              padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 32.h),
              child: Row(
                children: [
                  if (_roleService?.canEditMembers ?? false) ...[
                    Expanded(
                      flex: 3,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          _showEditMemberDialog(member, linkedUser: linkedUser);
                        },
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text('Edit Profil'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryColor,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          elevation: 0,
                        ),
                      ),
                    ),
                    if ((_roleService?.canDeleteMembers ?? false) && !(linkedUser?.isKetua ?? false)) ...[
                      SizedBox(width: 12.w),
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.red.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: IconButton(
                          onPressed: () {
                            Navigator.pop(context);
                            _confirmDelete(member, linkedUser: linkedUser);
                          },
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.red),
                          padding: EdgeInsets.all(14.w),
                        ),
                      ),
                    ],
                  ] else
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.white,
                          foregroundColor: const Color(0xFF1E293B),
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          elevation: 0,
                        ),
                        child: const Text('Tutup'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

  void _confirmDelete(MemberModel member, {UserModel? linkedUser}) {
    if (linkedUser?.isKetua ?? false) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Ketua tidak dapat dihapus dari daftar anggota'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.delete_forever_rounded, color: Colors.red, size: 40.sp),
              ),
              SizedBox(height: 24.h),
              Text(
                'Hapus Anggota?',
                style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold, color: const Color(0xFF1E293B)),
              ),
              SizedBox(height: 12.h),
              Text(
                'Apakah Anda yakin ingin menghapus ${member.name}? Tindakan ini tidak dapat dibatalkan.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[600], height: 1.5),
              ),
              SizedBox(height: 32.h),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(dialogContext),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                      ),
                      child: Text('Batal', style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold)),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(dialogContext);
                        try {
                          await _firestoreService.deleteMember(_tenantId!, member.id);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Anggota berhasil dihapus')),
                            );
                          }
                        } catch (e) {
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          }
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                        elevation: 0,
                      ),
                      child: const Text('Ya, Hapus', style: TextStyle(fontWeight: FontWeight.bold)),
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

  void _showEndYearConfirmation() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Tutup Tahun & Beri Bintang?'),
        content: const Text(
          'Proses ini akan:\n'
          '1. Memberi 1 bintang ke anggota poin tertinggi.\n'
          '2. Meriset poin semua anggota menjadi 0.\n\n'
          'Pastikan semua iuran tahun ini sudah terverifikasi.'
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              try {
                await _firestoreService.closeYearAndAwardStars(_tenantId!);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Tahun berhasil ditutup! Poin telah direset.')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal tutup tahun: $e')),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.orange),
            child: const Text('Tutup Tahun'),
          ),
        ],
      ),
    );
  }

  Widget _buildShimmerLoading() {
    return ListView.builder(
      padding: EdgeInsets.all(16.w),
      itemCount: 8,
      itemBuilder: (context, index) => _buildShimmerItem(),
    );
  }

  Widget _buildShimmerItem() {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        children: [
          Container(
            width: 50.w,
            height: 50.w,
            decoration: const BoxDecoration(color: Color(0xFFF1F5F9), shape: BoxShape.circle),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(width: 140.w, height: 16.h, decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4.r))),
                SizedBox(height: 8.h),
                Container(width: 100.w, height: 12.h, decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(4.r))),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Agt', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildDialogTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? helperText,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      maxLines: maxLines,
      decoration: _buildDialogInputDecoration(label, icon).copyWith(
        helperText: helperText,
        helperStyle: TextStyle(fontSize: 10.sp),
      ),
      validator: validator,
    );
  }

  InputDecoration _buildDialogInputDecoration(String label, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 20.sp),
      filled: true,
      fillColor: isDark 
          ? Colors.white.withValues(alpha: 0.05)
          : Colors.grey[50]?.withValues(alpha: 0.5) ?? Colors.grey[50],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: isDark ? Colors.grey[800]! : Colors.grey[300]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: isDark ? Colors.grey[800]! : Colors.grey[200]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: AppTheme.primaryColor, width: 1.5),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      labelStyle: TextStyle(
        fontSize: 14.sp, 
        color: isDark ? Colors.grey[400] : Colors.grey[600],
      ),
      floatingLabelStyle: TextStyle(
        fontSize: 14.sp,
        color: AppTheme.primaryColor,
        fontWeight: FontWeight.bold,
      ),
    );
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
                color: Colors.black.withValues(alpha: isDark ? 0.5 : 0.15),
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
                          color: Colors.white.withValues(alpha: 0.2),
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
                                color: Colors.orange.withValues(alpha: 0.3),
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

class _MemberCard extends StatelessWidget {
  final MemberModel member;
  final UserModel? linkedUser;
  final bool canEdit;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const _MemberCard({
    required this.member,
    this.linkedUser,
    this.canEdit = false,
    this.canDelete = false,
    required this.onTap,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final isParticipant = linkedUser != null 
        ? linkedUser!.contributionType == UserContributionType.voluntary
        : member.contributionType == MemberContributionType.voluntary;

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).brightness == Brightness.dark 
            ? const Color(0xFF1E293B) 
            : Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(
          color: Theme.of(context).brightness == Brightness.dark
              ? Colors.white.withValues(alpha: 0.1)
              : AppTheme.primaryColor.withValues(alpha: 0.05),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20.r),
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                // Avatar Section
                Hero(
                  tag: 'member_photo_${member.id}',
                  child: Container(
                    width: 54.w,
                    height: 54.w,
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.05),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: AppTheme.primaryColor.withValues(alpha: 0.1),
                        width: 2,
                      ),
                    ),
                    child: member.photoUrl != null 
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(27.r),
                        child: CustomNetworkImage(
                          imageUrl: member.photoUrl!,
                          isCircle: true,
                          placeholder: Center(child: SizedBox(width: 20.w, height: 20.w, child: const CircularProgressIndicator(strokeWidth: 2))),
                        ),
                          )
                        : Center(
                            child: Text(
                              member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                              style: TextStyle(
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          ),
                  ),
                ),
                SizedBox(width: 16.w),
                
                // Info Section
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                member.name,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15.sp,
                                  color: member.isActive 
                                      ? (Theme.of(context).brightness == Brightness.dark ? Colors.white : const Color(0xFF1E293B))
                                      : Colors.grey[400],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (member.linkedUserId != null)
                              FutureBuilder<bool>(
                                future: FirestoreService().getUserGlobalPremiumStatus(member.linkedUserId!),
                                builder: (context, snapshot) {
                                  if (snapshot.data == true) {
                                    return Padding(
                                      padding: EdgeInsets.only(left: 6.w),
                                      child: Icon(Icons.stars_rounded, color: Colors.amber, size: 16.sp),
                                    );
                                  }
                                  return const SizedBox.shrink();
                                },
                              ),
                          ],
                        ),
                      SizedBox(height: 6.h),
                      Row(
                        children: [
                          Icon(Icons.phone_rounded, size: 12.sp, color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[400] : Colors.grey[400]),
                          SizedBox(width: 4.w),
                          Text(
                            member.phone ?? '-',
                            style: TextStyle(
                              fontSize: 12.sp, 
                              color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[300] : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 8.h),
                      Row(
                        children: [
                          _buildMiniBadge(
                            isParticipant ? 'Tidak Wajib Iuran' : 'Wajib Iuran',
                            isParticipant ? Colors.blue : Colors.orange,
                          ),
                          if (!member.isActive) ...[
                            SizedBox(width: 6.w),
                            _buildMiniBadge('Non-Aktif', Colors.grey),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // Action / Chevron
                canEdit 
                  ? _buildActionMenu()
                  : Icon(Icons.chevron_right_rounded, color: Colors.grey[300], size: 24.sp),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildMiniBadge(String label, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(6.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 9.sp,
          fontWeight: FontWeight.bold,
          color: color.withValues(alpha: 0.8),
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  Widget _buildActionMenu() {
    return PopupMenuButton<String>(
      onSelected: (value) {
        if (value == 'edit') onEdit();
        if (value == 'delete') onDelete();
      },
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      icon: Icon(Icons.more_vert_rounded, color: Colors.grey[400]),
      itemBuilder: (context) => [
        PopupMenuItem(
          value: 'edit',
          child: Row(
            children: [
              Icon(Icons.edit_outlined, size: 18.sp, color: AppTheme.primaryColor),
              SizedBox(width: 12.w),
              const Text('Edit'),
            ],
          ),
        ),
        if (canDelete)
          PopupMenuItem(
            value: 'delete',
            child: Row(
              children: [
                Icon(Icons.delete_outline_rounded, size: 18.sp, color: Colors.red),
                SizedBox(width: 12.w),
                const Text('Hapus', style: TextStyle(color: Colors.red)),
              ],
            ),
          ),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final Color? color;

  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: (color ?? Colors.grey).withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(icon, size: 20.sp, color: color ?? Colors.grey),
        ),
        SizedBox(width: 16.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 11.sp, 
                  color: Theme.of(context).brightness == Brightness.dark ? Colors.grey[400] : Colors.grey[500], 
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                value,
                style: TextStyle(
                  fontSize: 14.sp, 
                  fontWeight: FontWeight.bold, 
                  color: Theme.of(context).brightness == Brightness.dark
                      ? Colors.grey[300]
                      : const Color(0xFF334155),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
