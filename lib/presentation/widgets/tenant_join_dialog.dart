import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/app/theme.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/presentation/pages/scan_qr_page.dart';

class TenantJoinDialog extends StatefulWidget {
  final VoidCallback? onSuccess; // Optional callback after successful join
  final String? initialCode;

  const TenantJoinDialog({super.key, this.onSuccess, this.initialCode});

  @override
  State<TenantJoinDialog> createState() => _TenantJoinDialogState();
}

class _TenantJoinDialogState extends State<TenantJoinDialog> {
  final _firestoreService = FirestoreService();
  final _codeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _noteController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  
  bool _isLoading = false;

  bool _hasAuthPhone = false;

  @override
  void initState() {
    super.initState();
    if (widget.initialCode != null) {
      _codeController.text = widget.initialCode!;
    }
    _checkPhoneAvailability();
  }

  Future<void> _checkPhoneAvailability() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    // 1. Check Firebase Auth
    if (user.phoneNumber != null && user.phoneNumber!.isNotEmpty) {
      _phoneController.text = user.phoneNumber!;
      setState(() => _hasAuthPhone = true);
      return;
    }

    // 2. Check SharedPreferences (Local Cache from registration)
    final prefs = await SharedPreferences.getInstance();
    final savedPhone = prefs.getString('registered_phone_number');
    if (savedPhone != null && savedPhone.isNotEmpty) {
      if (mounted) {
        setState(() {
          _phoneController.text = savedPhone;
          _hasAuthPhone = true;
        });
      }
      return;
    }

    // 3. Last Resort: Check Firestore in any existing tenant the user might belong to
    try {
      final existingUserData = await _firestoreService.findUserByUid(user.uid);
      if (existingUserData != null && (existingUserData.phone?.isNotEmpty ?? false)) {
        if (mounted) {
          setState(() {
            _phoneController.text = existingUserData.phone ?? '';
            _hasAuthPhone = true;
          });
        }
      }
    } catch (e) {
      debugPrint('Error finding existing user phone: $e');
    }
  }

  @override
  void dispose() {
    _codeController.dispose();
    _phoneController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
      child: Container(
        constraints: BoxConstraints(maxWidth: 500.w),
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.circular(28.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.2),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header Gradient
              Container(
                padding: EdgeInsets.symmetric(vertical: 24.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.secondaryColor, AppTheme.primaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                ),
                child: Center(
                  child: Column(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.2),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.group_add_rounded, color: Colors.white, size: 32.sp),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'Gabung Grup',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        'Masukkan kode untuk bergabung',
                        style: TextStyle(
                          color: Colors.white.withValues(alpha: 0.8),
                          fontSize: 12.sp,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              
              Padding(
                padding: EdgeInsets.all(24.w),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildLabel('Kode Registrasi', isDark),
                      TextFormField(
                        controller: _codeController,
                        textCapitalization: TextCapitalization.characters,
                        decoration: _inputDecoration(
                          label: 'Kode Grup',
                          icon: Icons.vpn_key_rounded,
                          hint: 'Contoh: ABC123',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.qr_code_scanner_rounded),
                            onPressed: _handleScan,
                            color: AppTheme.primaryColor,
                            tooltip: 'Scan QR Code',
                          ),
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Kode grup wajib diisi' : null,
                      ),
                      SizedBox(height: 20.h),
                      
                      _buildLabel('Kontak & Identitas', isDark),
                      if (_hasAuthPhone)
                        Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.05),
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8.w),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryColor.withValues(alpha: 0.1),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.phone_android_rounded, color: AppTheme.primaryColor, size: 20.sp),
                              ),
                              SizedBox(width: 14.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Nomor Whatsapp Anda',
                                      style: TextStyle(
                                        fontSize: 11.sp, 
                                        color: isDark ? Colors.white70 : Colors.grey[600],
                                      ),
                                    ),
                                    Text(
                                      _phoneController.text,
                                      style: TextStyle(
                                        fontSize: 15.sp, 
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Icon(Icons.verified_user_rounded, color: AppTheme.successColor, size: 22.sp),
                            ],
                          ),
                        )
                      else
                        TextFormField(
                          controller: _phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: _inputDecoration(
                            label: 'Nomor Whatsapp',
                            icon: Icons.phone_rounded,
                            hint: '08xxxxxxxxxx',
                          ),
                          validator: (v) => v?.isEmpty ?? true ? 'Nomor Whatsapp wajib diisi' : null,
                        ),
                      SizedBox(height: 16.h),
                      TextFormField(
                        controller: _noteController,
                        decoration: _inputDecoration(
                          label: 'Catatan (Opsional)',
                          icon: Icons.info_outline_rounded,
                          hint: 'Misal: Nama lengkap atau alamat',
                        ),
                      ),
                      
                      SizedBox(height: 32.h),
                      
                      // Actions
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isLoading ? null : () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                                side: BorderSide(color: Colors.grey.shade300),
                              ),
                              child: Text(
                                'Batal', 
                                style: TextStyle(color: isDark ? Colors.white70 : Colors.grey[700]),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleJoin,
                              style: ElevatedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                                elevation: 0,
                              ),
                              child: _isLoading
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
                                    )
                                  : const Text('Kirim Permintaan', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(String text, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h, left: 4.w),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.bold,
          color: isDark ? AppTheme.primaryColor : AppTheme.secondaryColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20.sp, color: AppTheme.secondaryColor),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: Colors.grey.withValues(alpha: 0.05),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.r),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.r),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14.r),
        borderSide: BorderSide(color: AppTheme.secondaryColor, width: 1.5),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      labelStyle: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white70 : Colors.grey[600]),
    );
  }

  Future<void> _handleJoin() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      
      try {
        final tenantId = _codeController.text.trim();
        var phone = _phoneController.text.trim();
        final tenant = await _firestoreService.getTenant(tenantId);
        
        if (tenant == null) {
           ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Kode grup tidak ditemukan')),
          );
           setState(() => _isLoading = false);
          return;
        }
        
        final user = FirebaseAuth.instance.currentUser!;
        
        // OPTIONAL: Check if phone number is already linked (for debugging only)
        // This may fail for new users who don't have permission to read members collection
        // It's wrapped in try-catch to not block the join flow
        try {
          var matchedMember = await _firestoreService.findMemberByPhone(tenantId, phone);
          debugPrint('DEBUG JOIN: Input phone=$phone, Matched (exact)=${matchedMember?.name}');
          
          if (matchedMember == null) {
            if (phone.startsWith('+62')) {
              final localPhone = '0${phone.substring(3)}';
              matchedMember = await _firestoreService.findMemberByPhone(tenantId, localPhone);
              debugPrint('DEBUG JOIN: Tried local format=$localPhone, Matched=${matchedMember?.name}');
            } else if (phone.startsWith('0')) {
              final intlPhone = '+62${phone.substring(1)}';
              matchedMember = await _firestoreService.findMemberByPhone(tenantId, intlPhone);
              debugPrint('DEBUG JOIN: Tried intl format=$intlPhone, Matched=${matchedMember?.name}');
            }
          }
          
          debugPrint('DEBUG JOIN: Final matchedMember=${matchedMember?.name}, linkedUserId=${matchedMember?.linkedUserId}');
        } catch (e) {
          // Expected for new users - they don't have permission to read members collection
          debugPrint('DEBUG JOIN: Could not check member by phone (expected for new users): $e');
        }
        
        // Note: We no longer reject users if their phone matches an already-linked member.
        // This allows family members sharing a phone number to register separate accounts.
        // Admin will resolve the linking in the PendingUsersPage.
        
        // Check if user already exists in this tenant
        final existingUser = await _firestoreService.getUser(tenantId, user.uid);
        
        if (existingUser != null) {
          if (existingUser.isApproved) {
            if (mounted) {
              setState(() => _isLoading = false);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Anda sudah menjadi anggota grup ini')),
              );
              Navigator.pop(context);
            }
            return;
          }
          if (existingUser.isPending) {
            if (mounted) {
              setState(() => _isLoading = false);
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('Permintaan Anda masih menunggu persetujuan admin.'),
                  backgroundColor: Colors.orange,
                ),
              );
              widget.onSuccess?.call();
            }
            return;
          }
          // If Rejected, allow re-join (delete old record first)
          if (existingUser.status == UserStatus.rejected) {
            await _firestoreService.removeUserFromTenant(tenantId, user.uid);
          }
        }

        // ALL requests go to pending - admin must approve and link manually
        await _firestoreService.createUserFromAuthPending(
          tenantId, 
          user, 
          phone,
          requestNote: _noteController.text.trim(),
        );
        
        if (mounted) {
          Navigator.pop(context); // Close Join Dialog
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('Permintaan bergabung berhasil dikirim. Menunggu persetujuan admin.'),
              backgroundColor: Colors.orange,
              duration: const Duration(seconds: 4),
            ),
          );
          widget.onSuccess?.call(); // Refresh the list on TenantSelectionPage
        }
      } catch (e) {
        if (mounted) {
           setState(() => _isLoading = false);
           ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
        }
      }
    }
  }

  void _showPendingDialog(BuildContext context, String tenantId, String userId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StreamBuilder<UserModel?>(
        stream: _firestoreService.getUserStream(tenantId, userId),
        builder: (context, snapshot) {
          // Auto-redirect if active
          if (snapshot.hasData && snapshot.data?.status == UserStatus.active) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                Navigator.pop(context); // Close pending dialog
                if (widget.onSuccess != null) {
                   widget.onSuccess!();
                } else {
                   context.go('/dashboard');
                }
              }
            });
          }
           // Auto-logout if rejected
          if (snapshot.hasData && snapshot.data?.status == UserStatus.rejected) {
             WidgetsBinding.instance.addPostFrameCallback((_) async {
               if (context.mounted) {
                 await FirebaseAuth.instance.signOut();
                 Navigator.pop(context);
                 context.go('/login');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Pendaftaran Anda ditolak.')),
                  );
               }
             });
          }

          return AlertDialog(
            icon: Icon(Icons.hourglass_top, size: 48.sp, color: Colors.orange),
            title: const Text('Menunggu Persetujuan'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nomor Whatsapp Anda tidak ditemukan dalam daftar anggota.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14.sp),
                ),
                SizedBox(height: 12.h),
                Text(
                  'Pendaftaran Anda akan ditinjau oleh admin. Silakan tunggu persetujuan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                ),
                 if (snapshot.connectionState == ConnectionState.waiting)
                  Padding(
                    padding: EdgeInsets.only(top: 16.h),
                    child: const SizedBox(
                      width: 20, 
                      height: 20, 
                      child: CircularProgressIndicator(strokeWidth: 2)
                    ),
                  ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (mounted) {
                    Navigator.pop(context);
                    context.go('/login');
                  }
                },
                child: const Text('Batal & Logout'),
              ),
            ],
          );
        }
      ),
    );
  }

  Future<void> _handleScan() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const ScanQrPage()),
    );

    if (result != null && result is String) {
      setState(() {
        _codeController.text = result;
      });
    }
  }
}
