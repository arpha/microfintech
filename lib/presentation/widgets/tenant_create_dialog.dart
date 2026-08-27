import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/app/theme.dart';

class TenantCreateDialog extends StatefulWidget {
  final VoidCallback? onSuccess; // Optional callback after successful creation

  const TenantCreateDialog({super.key, this.onSuccess});

  @override
  State<TenantCreateDialog> createState() => _TenantCreateDialogState();
}

class _TenantCreateDialogState extends State<TenantCreateDialog> {
  final _firestoreService = FirestoreService();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _formKey = GlobalKey<FormState>();
  
  bool _isLoading = false;
  String _frequency = 'monthly';

  final _monthNames = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];
  
  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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
                    colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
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
                        child: Icon(Icons.add_business_rounded, color: Colors.white, size: 32.sp),
                      ),
                      SizedBox(height: 12.h),
                      Text(
                        'Buat Grup Baru',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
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
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildLabel('Informasi Grup'),
                      TextFormField(
                        controller: _nameController,
                        decoration: _inputDecoration(
                          label: 'Nama Grup',
                          icon: Icons.groups_rounded,
                          hint: 'Contoh: Paguyuban Warga RT 01',
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Nama grup wajib diisi' : null,
                      ),
                      SizedBox(height: 20.h),
                      
                      _buildLabel('Detail Iuran'),
                      TextFormField(
                        controller: _amountController,
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(
                          label: 'Nominal Iuran',
                          icon: Icons.payments_rounded,
                          prefixText: 'Rp ',
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Nominal wajib diisi' : null,
                      ),
                      SizedBox(height: 16.h),
                      
                      DropdownButtonFormField<String>(
                        value: _frequency,
                        decoration: _inputDecoration(
                          label: 'Frekuensi Iuran',
                          icon: Icons.sync_rounded,
                        ),
                        icon: Icon(Icons.keyboard_arrow_down_rounded, color: AppTheme.primaryColor),
                        items: const [
                          DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                        ],
                        onChanged: (v) => setState(() {
                          _frequency = v!;
                        }),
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
                              child: Text('Batal', style: TextStyle(color: Colors.grey[700])),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: _isLoading ? null : _handleCreate,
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
                                  : const Text('Buat Grup Sekarang', style: TextStyle(fontWeight: FontWeight.bold)),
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

  Widget _buildLabel(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h, left: 4.w),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 13.sp,
          fontWeight: FontWeight.bold,
          color: AppTheme.primaryColor,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String label,
    required IconData icon,
    String? hint,
    String? prefixText,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixText: prefixText,
      prefixIcon: Icon(icon, size: 20.sp, color: AppTheme.primaryColor),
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
        borderSide: BorderSide(color: AppTheme.primaryColor, width: 1.5),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      labelStyle: TextStyle(color: Colors.grey[600]),
    );
  }

  Future<void> _handleCreate() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isLoading = true);
      
      try {
        final user = FirebaseAuth.instance.currentUser!;
        
        int dueDay = 10; // Default monthly due date

        final tenant = TenantModel(
          id: '',
          name: _nameController.text.trim(),
          createdBy: user.uid,
          createdAt: DateTime.now(),
          config: TenantConfig(
            contributionAmount: double.parse(_amountController.text),
            contributionFrequency: _frequency,
            contributionDueDay: dueDay,
            hasArisan: true,
          ),
        );
        
        final createdTenant = await _firestoreService.createTenant(tenant);
        

        // Create user as ketua
        await _firestoreService.createUserFromAuth(
          createdTenant.id,
          user,
          'ketua',
        );

        // Create Member profile for Ketua
        final newMember = MemberModel(
          id: '', // Generated by Firestore
          name: user.displayName ?? _nameController.text.trim(), // Use tenant name as fallback if no display name
          phone: user.phoneNumber ?? '',
          address: '',
          isActive: true,
          joinedAt: DateTime.now(),
          tenantId: createdTenant.id,
        );

        final createdMember = await _firestoreService.createMember(createdTenant.id, newMember);

        // Link User to Member
        await _firestoreService.linkUserToMember(createdTenant.id, user.uid, createdMember.id);
        
        if (mounted) {
           // FIX: Switch to new tenant immediately so UI updates
           await TenantService.instance.switchTenant(createdTenant.id);

          if (widget.onSuccess != null) {
            widget.onSuccess!();
             Navigator.pop(context); // Close dialog
          } else {
             // Default behavior for TenantSelectionPage
             Navigator.pop(context); // Close dialog
             context.go('/dashboard'); 
          }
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
}
