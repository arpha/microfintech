import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class RoleManagementPage extends StatefulWidget {
  const RoleManagementPage({super.key});

  @override
  State<RoleManagementPage> createState() => _RoleManagementPageState();
}

class _RoleManagementPageState extends State<RoleManagementPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;
  String? _currentUserId;

  @override
  void initState() {
    super.initState();
    _currentUserId = FirebaseAuth.instance.currentUser?.uid;
    _loadTenantId();
  }

  Future<void> _loadTenantId() async {
    if (_currentUserId != null) {
      final prefs = await SharedPreferences.getInstance();
      String? tenantId = prefs.getString('selected_tenant_id');
      
      tenantId ??= await _firestoreService.getUserTenantId(_currentUserId!);
      
      if (mounted) {
        setState(() => _tenantId = tenantId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Manajemen Pengurus'),
        elevation: 0,
        backgroundColor: Colors.transparent,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Premium Header Background
          Container(
            height: 280.h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.primaryColor.withOpacity(0.8),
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
                  top: -40.h,
                  right: -40.w,
                  child: Container(
                    width: 180.w,
                    height: 180.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.08),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -30.h,
                  left: -30.w,
                  child: Container(
                    width: 140.w,
                    height: 140.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          StreamBuilder<List<UserModel>>(
            stream: _firestoreService.getUsersStream(_tenantId!),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }

              final users = snapshot.data ?? [];
              final displayedUsers = users.where((u) => u.status == UserStatus.active).toList();

              if (displayedUsers.isEmpty) {
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.people_outline_rounded, size: 64.sp, color: Colors.grey[300]),
                      SizedBox(height: 16.h),
                      Text('Tidak ada pengguna aktif', style: TextStyle(color: Colors.grey, fontSize: 14.sp)),
                    ],
                  ),
                );
              }

              return ListView.builder(
                padding: EdgeInsets.fromLTRB(20.w, 100.h, 20.w, 100.h),
                physics: const BouncingScrollPhysics(),
                itemCount: displayedUsers.length,
                itemBuilder: (context, index) {
                  final user = displayedUsers[index];
                  return _UserRoleCard(
                    user: user,
                    isCurrentUser: user.id == _currentUserId,
                    onUpdateRole: (newRole) => _handleRoleUpdate(user, newRole, displayedUsers),
                    isDark: isDark,
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Future<void> _handleRoleUpdate(
      UserModel targetUser, UserRole newRole, List<UserModel> allUsers) async {
    if (targetUser.role == newRole) return;

    // Security check: Prevent removing the last Ketua
    if (targetUser.role == UserRole.ketua && newRole != UserRole.ketua) {
      final ketuaCount = allUsers.where((u) => u.role == UserRole.ketua).length;
      if (ketuaCount <= 1) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Tidak bisa mengubah role. Minimal harus ada 1 Ketua.'),
              backgroundColor: Colors.red,
            ),
          );
        }
        return;
      }
    }

    // Confirm dialog
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).scaffoldBackgroundColor,
            borderRadius: BorderRadius.circular(24.r),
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
              // Header Gradient
              Container(
                padding: EdgeInsets.symmetric(vertical: 24.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      AppTheme.primaryColor,
                      AppTheme.primaryColor.withOpacity(0.8),
                    ],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                ),
                child: Center(
                  child: Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.manage_accounts_rounded,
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
                      'Konfirmasi Perubahan',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Theme.of(context).textTheme.bodyLarge?.color,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    RichText(
                      textAlign: TextAlign.center,
                      text: TextSpan(
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Theme.of(context).textTheme.bodyMedium?.color,
                          height: 1.5,
                          fontFamily: 'Inter', // Ensuring font consistency
                        ),
                        children: [
                          const TextSpan(text: 'Apakah Anda yakin ingin mengubah peran '),
                          TextSpan(
                            text: targetUser.name,
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const TextSpan(text: ' dari '),
                          TextSpan(
                            text: _getRoleName(targetUser.role),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _getRoleColor(targetUser.role),
                            ),
                          ),
                          const TextSpan(text: ' menjadi '),
                          TextSpan(
                            text: _getRoleName(newRole),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: _getRoleColor(newRole),
                            ),
                          ),
                          const TextSpan(text: '?'),
                        ],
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
                              backgroundColor: AppTheme.primaryColor,
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              elevation: 0,
                            ),
                            child: const Text(
                              'Ya, Ubah',
                              style: TextStyle(
                                color: Colors.white,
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
      try {
        await _firestoreService.updateUserRole(_tenantId!, targetUser.id, newRole);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Role berhasil diubah'),
              backgroundColor: AppTheme.successColor,
            ),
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
  }

  String _getRoleName(UserRole role) {
    switch (role) {
      case UserRole.superadmin:
        return 'Super Admin';
      case UserRole.ketua:
        return 'Ketua Paguyuban';
      case UserRole.bendahara:
        return 'Bendahara';
      case UserRole.anggota:
        return 'Anggota';
      default:
        return 'Anggota';
    }
  }

  Color _getRoleColor(UserRole role) {
    switch (role) {
      case UserRole.ketua:
        return Colors.purple;
      case UserRole.bendahara:
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}

class _UserRoleCard extends StatelessWidget {
  final UserModel user;
  final bool isCurrentUser;
  final Function(UserRole) onUpdateRole;
  final bool isDark;

  const _UserRoleCard({
    required this.user,
    required this.isCurrentUser,
    required this.onUpdateRole,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    final roleColor = _getRoleColor(user.role);
    
    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.transparent,
        ),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          leading: Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              color: roleColor.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(_getRoleIcon(user.role), color: roleColor, size: 24.sp),
            ),
          ),
          title: Text(
            '${user.name} ${isCurrentUser ? '(Anda)' : ''}', 
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontWeight: FontWeight.w700, 
              fontSize: 15.sp,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          subtitle: Text(
            _getRoleName(user.role), 
            style: TextStyle(
              fontSize: 12.sp, 
              color: roleColor,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: Icon(Icons.keyboard_arrow_down_rounded, color: Colors.grey[400]),
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Divider(color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[100]),
                  SizedBox(height: 8.h),
                  Text(
                    'Ubah Peran Pengguna:',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white38 : Colors.grey[400],
                      letterSpacing: 0.5,
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      _RoleActionButton(
                        label: 'Ketua',
                        icon: Icons.admin_panel_settings_rounded,
                        color: Colors.purple,
                        isSelected: user.role == UserRole.ketua,
                        onTap: () => onUpdateRole(UserRole.ketua),
                        isDark: isDark,
                      ),
                      _RoleActionButton(
                        label: 'Bendahara',
                        icon: Icons.account_balance_wallet_rounded,
                        color: Colors.blue,
                        isSelected: user.role == UserRole.bendahara,
                        onTap: () => onUpdateRole(UserRole.bendahara),
                        isDark: isDark,
                      ),
                      _RoleActionButton(
                        label: 'Anggota',
                        icon: Icons.person_rounded,
                        color: Colors.grey,
                        isSelected: user.role == UserRole.anggota,
                        onTap: () => onUpdateRole(UserRole.anggota),
                        isDark: isDark,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _getRoleName(UserRole role) {
    switch (role) {
      case UserRole.ketua: return 'Ketua Paguyuban';
      case UserRole.bendahara: return 'Bendahara';
      case UserRole.anggota: return 'Anggota';
      default: return 'Anggota';
    }
  }

  Color _getRoleColor(UserRole role) {
    switch (role) {
      case UserRole.ketua:
        return Colors.purple;
      case UserRole.bendahara:
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  IconData _getRoleIcon(UserRole role) {
    switch (role) {
      case UserRole.ketua:
        return Icons.admin_panel_settings_rounded;
      case UserRole.bendahara:
        return Icons.account_balance_wallet_rounded;
      default:
        return Icons.person_rounded;
    }
  }
}

class _RoleActionButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;
  final bool isDark;

  const _RoleActionButton({
    required this.label,
    required this.icon,
    required this.color,
    required this.isSelected,
    required this.onTap,
    required this.isDark,
  });

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        width: 80.w,
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          color: isSelected ? color : (isDark ? Colors.white10 : Colors.grey[50]),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isSelected ? color : (isDark ? Colors.white.withValues(alpha: 0.1) : Colors.grey[200]!),
          ),
          boxShadow: isSelected ? [
            BoxShadow(
              color: color.withValues(alpha: 0.3),
              blurRadius: 8,
              offset: const Offset(0, 4),
            )
          ] : null,
        ),
        child: Column(
          children: [
            Icon(
              icon, 
              color: isSelected ? Colors.white : color.withValues(alpha: 0.6), 
              size: 20.sp,
            ),
            SizedBox(height: 4.h),
            Text(
              label,
              style: TextStyle(
                fontSize: 10.sp,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.white : (isDark ? Colors.white60 : Colors.grey[700]),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
