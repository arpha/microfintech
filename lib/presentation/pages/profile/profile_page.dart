import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/services/auth_service.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key});

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _authService = AuthService();
  final _firestoreService = FirestoreService();
  User? _user;
  UserModel? _userModel; // Changed from Map to UserModel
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
      // 1. Get tenants info for switcher
      _userTenants = await _firestoreService.getUserTenants(user.uid);

      // 2. Get current tenant from prefs or default
      String? currentTenantId;
      if (_userTenants.isNotEmpty) {
         final prefs = await SharedPreferences.getInstance();
         currentTenantId = prefs.getString('selected_tenant_id');
         
         if (currentTenantId == null || !_userTenants.any((t) => t['tenantId'] == currentTenantId)) {
           currentTenantId = _userTenants.first['tenantId'];
         }
      }

      if (currentTenantId != null) {
        final userData = await _firestoreService.getCurrentUser(currentTenantId, user.uid);
        if (mounted) {
          setState(() {
            _user = user;
            _userModel = userData;
            _isLoading = false;
          });
        }
      } else {
         if (mounted) setState(() => _isLoading = false);
      }
    }
  }

  void _showTenantSwitcher() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pilih Paguyuban'),
        children: _userTenants.map((tenant) {
          final isSelected = tenant['tenantId'] == _userModel?.tenantId;
          return SimpleDialogOption(
            onPressed: () async {
              Navigator.pop(context);
               if (!isSelected) {
                final prefs = await SharedPreferences.getInstance();
                await prefs.setString('selected_tenant_id', tenant['tenantId']);
                
                if (mounted) {
                   // Force reload entire app navigation
                   context.go('/dashboard'); 
                }
              }
            },
            child: Row(
              children: [
                Icon(
                  isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: isSelected ? AppTheme.primaryColor : Colors.grey,
                ),
                SizedBox(width: 12.w),
                Text(tenant['tenantName']),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  Future<void> _handleLogout() async {
    try {
      await _authService.signOut();
      // GoRouter redirect will handle navigation
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error logging out: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final email = _user?.email ?? 'No Email';
    final name = _userModel?.name ?? _user?.displayName ?? 'Pengguna';
    
    // Correct Role Logic
    final isAdmin = _userModel?.isAdmin ?? false;
    final roleName = _userModel?.role.name.toUpperCase() ?? 'ANGGOTA';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil Saya'),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(24.w),
        child: Column(
          children: [
            // Avatar
            Center(
              child: CircleAvatar(
                radius: 50.r,
                backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                child: Text(
                  name.isNotEmpty ? name[0].toUpperCase() : '?',
                  style: TextStyle(
                    fontSize: 40.sp,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.primaryColor,
                  ),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            
            // Name & Email
            Text(
              name,
              style: TextStyle(
                fontSize: 24.sp,
                fontWeight: FontWeight.bold,
              ),
              textAlign: TextAlign.center,
            ),
            SizedBox(height: 4.h),
            Text(
              email,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey,
              ),
            ),
            SizedBox(height: 24.h),

            // Role Badge
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: isAdmin ? AppTheme.primaryColor : Colors.grey[200],
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Text(
                isAdmin ? 'Administrator' : roleName,
                style: TextStyle(
                  color: isAdmin ? Colors.white : Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(height: 40.h),

            // Info Card
            Card(
              child: Column(
                children: [
                   ListTile(
                    leading: const Icon(Icons.privacy_tip_outlined),
                    title: const Text('Ubah Password'),
                    trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                    onTap: () => _showChangePasswordDialog(),
                  ),
                  if (_userTenants.length > 1) ...[
                    const Divider(),
                    ListTile(
                      leading: const Icon(Icons.swap_horiz),
                      title: const Text('Ganti Paguyuban'),
                      trailing: const Icon(Icons.arrow_forward_ios, size: 16),
                      onTap: () => _showTenantSwitcher(),
                    ),
                  ],
                  const Divider(),
                  ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('Versi Aplikasi'),
                    trailing: Text('1.0.0', style: TextStyle(color: Colors.grey, fontSize: 12.sp)),
                  ),
                ],
              ),
            ),
            SizedBox(height: 40.h),

            // Logout Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _handleLogout,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.errorColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
                icon: const Icon(Icons.logout),
                label: const Text('Keluar Aplikasi'),
              ),
            ),
          ],
        ),
      ),
    );
  }


  void _showChangePasswordDialog() {
    final currentPasswordController = TextEditingController();
    final newPasswordController = TextEditingController();
    final confirmPasswordController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    bool obscureCurrent = true;
    bool obscureNew = true;
    bool obscureConfirm = true;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Ubah Password'),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: currentPasswordController,
                    decoration: InputDecoration(
                      labelText: 'Password Saat Ini',
                      suffixIcon: IconButton(
                        icon: Icon(obscureCurrent ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setDialogState(() => obscureCurrent = !obscureCurrent),
                      ),
                    ),
                    obscureText: obscureCurrent,
                    validator: (value) => value!.isEmpty ? 'Harus diisi' : null,
                  ),
                  SizedBox(height: 16.h),
                  TextFormField(
                    controller: newPasswordController,
                    decoration: InputDecoration(
                      labelText: 'Password Baru',
                      suffixIcon: IconButton(
                        icon: Icon(obscureNew ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setDialogState(() => obscureNew = !obscureNew),
                      ),
                    ),
                    obscureText: obscureNew,
                    validator: (value) {
                      if (value == null || value.isEmpty) return 'Harus diisi';
                      if (value.length < 6) return 'Minimal 6 karakter';
                      return null;
                    },
                  ),
                  SizedBox(height: 16.h),
                  TextFormField(
                    controller: confirmPasswordController,
                    decoration: InputDecoration(
                      labelText: 'Konfirmasi Password Baru',
                      suffixIcon: IconButton(
                        icon: Icon(obscureConfirm ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setDialogState(() => obscureConfirm = !obscureConfirm),
                      ),
                    ),
                    obscureText: obscureConfirm,
                    validator: (value) {
                      if (value != newPasswordController.text) return 'Password tidak sama';
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        if (formKey.currentState!.validate()) {
                          setDialogState(() => isLoading = true);
                          try {
                            await _authService.updatePassword(
                              currentPassword: currentPasswordController.text,
                              newPassword: newPasswordController.text,
                            );
                            if (mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Password berhasil diubah'),
                                  backgroundColor: AppTheme.successColor,
                                ),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isLoading = false);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('$e'),
                                backgroundColor: AppTheme.errorColor,
                              ),
                            );
                          }
                        }
                      },
                child: isLoading
                    ? SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Simpan'),
              ),
            ],
          );
        },
      ),
    );
  }
}
