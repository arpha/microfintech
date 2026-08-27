import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:go_router/go_router.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/iap_service.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

class TenantSettingsPage extends StatefulWidget {
  final String? initialAction;
  const TenantSettingsPage({super.key, this.initialAction});

  @override
  State<TenantSettingsPage> createState() => _TenantSettingsPageState();
}

class _TenantSettingsPageState extends State<TenantSettingsPage> {
  final _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();
  
  String? _tenantId;
  TenantModel? _tenant;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isPremium = false;
  bool _isAutoRenewing = false;
  DateTime? _premiumEndDate;
  String? _premiumPackage;

  // Form controllers
  final _tenantNameController = TextEditingController();
  final _bankNameController = TextEditingController();
  final _bankAccountNoController = TextEditingController();
  final _bankAccountNameController = TextEditingController();
  final _contributionAmountController = TextEditingController();
  final _dueDayController = TextEditingController();
  
  String _selectedFrequency = 'monthly';
  int _selectedMonth = 1; // 1-12
  
  StreamSubscription<PurchaseDetails>? _iapSubscription;

  final _monthNames = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  @override
  void initState() {
    super.initState();
    _loadTenant();
    
    // Handle initial action
    if (widget.initialAction == 'upgrade') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showPremiumManagementDialog();
      });
    }

    // Subscribe to IAP updates
    _iapSubscription = IAPService.instance.purchaseUpdates.listen((purchase) {
      _handlePurchaseUpdate(purchase);
    });
  }

  void _handlePurchaseUpdate(PurchaseDetails purchase) {
    if (purchase.status == PurchaseStatus.purchased || purchase.status == PurchaseStatus.restored) {
      // Determine duration based on productId
      int days = 30;
      String package = 'Monthly PRO';
      
      if (purchase.productID == 'pro_monthly') {
        days = 30;
        package = 'Premium PRO Bulanan';
      } else if (purchase.productID == 'pro_yearly') {
        days = 365;
        package = 'Premium PRO Tahunan';
      }
      
      _updatePremiumStatus(days, package);
    } else if (purchase.status == PurchaseStatus.error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Pembelian gagal: ${purchase.error?.message ?? "Unknown error"}'))
        );
      }
    }
  }

  @override
  void dispose() {
    _tenantNameController.dispose();
    _bankNameController.dispose();
    _bankAccountNoController.dispose();
    _bankAccountNameController.dispose();
    _contributionAmountController.dispose();
    _dueDayController.dispose();
    _iapSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadTenant() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final prefs = await SharedPreferences.getInstance();
      String? tenantId = prefs.getString('selected_tenant_id');
      
      tenantId ??= await _firestoreService.getUserTenantId(uid);
      
      if (tenantId != null) {
        final tenant = await _firestoreService.getTenant(tenantId);
        if (mounted && tenant != null) {
          setState(() {
            _tenantId = tenantId;
            _tenant = tenant;
            _isLoading = false;
            
            // Populate form
            _tenantNameController.text = tenant.name;
            _bankNameController.text = tenant.config.bankName ?? '';
            _bankAccountNoController.text = tenant.config.bankAccountNo ?? '';
            _bankAccountNameController.text = tenant.config.bankAccountName ?? '';
            _contributionAmountController.text = 
                tenant.config.contributionAmount.toStringAsFixed(0);
            _dueDayController.text = tenant.config.contributionDueDay.toString();
            
            _selectedFrequency = tenant.config.contributionFrequency;
            _selectedMonth = tenant.config.contributionDueMonth ?? 1;
            
            _isPremium = tenant.isPremium;
            _isAutoRenewing = tenant.isAutoRenewing;
            _premiumEndDate = tenant.premiumEndDate;
            _premiumPackage = tenant.premiumPackage;
          });
          
          // SYNC TO GLOBAL SERVICE
          TenantService.instance.updateCurrentTenant(tenant);
        }
      }
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final newConfig = _tenant!.config.copyWith(
        bankName: _bankNameController.text.trim(),
        bankAccountNo: _bankAccountNoController.text.trim(),
        bankAccountName: _bankAccountNameController.text.trim(),
        contributionAmount: double.parse(_contributionAmountController.text),
        contributionDueDay: int.parse(_dueDayController.text),
        contributionFrequency: _selectedFrequency,
        contributionDueMonth: _selectedFrequency == 'yearly' ? _selectedMonth : null,
      );

      await _firestoreService.updateTenantConfig(_tenantId!, newConfig);
      
      // Update tenant info (name)
      await _firestoreService.updateTenantInfo(
        _tenantId!, 
        name: _tenantNameController.text.trim(),
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengaturan berhasil disimpan'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        // Back to profile
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_isLoading) {
      return Scaffold(
        backgroundColor: isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
        appBar: AppBar(
          title: const Text('Pengaturan Grup'),
          backgroundColor: Colors.transparent,
          elevation: 0,
        ),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      backgroundColor: isDark ? AppTheme.darkBackground : AppTheme.lightBackground,
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Pengaturan Grup'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveSettings,
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            child: _isSaving
                ? SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Text('Simpan'),
          ),
        ],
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
              borderRadius: BorderRadius.only(
                bottomLeft: Radius.circular(32.r),
                bottomRight: Radius.circular(32.r),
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
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30.h,
                  left: -30.w,
                  child: Container(
                    width: 100.w,
                    height: 100.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Form(
            key: _formKey,
            child: ListView(
              padding: EdgeInsets.fromLTRB(20.w, 100.h, 20.w, 32.h),
              children: [
                _buildPremiumSection(isDark),
                SizedBox(height: 24.h),
                _buildSectionCard(
                    title: 'Profil & Rekening',
                    subtitle: 'Pengenal grup dan tujuan pembayaran iuran',
                    icon: Icons.business_rounded,
                    isDark: isDark,
                    children: [
                      _buildTextField(
                        controller: _tenantNameController,
                        label: 'Nama Grup',
                        hint: 'Contoh: Grup Mandiri Sejahtera',
                        icon: Icons.groups_rounded,
                        isDark: isDark,
                        validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 20.h),
                      _buildTextField(
                        controller: _bankNameController,
                        label: 'Nama Bank',
                        hint: 'Contoh: BCA, Mandiri, BRI',
                        icon: Icons.account_balance_rounded,
                        isDark: isDark,
                        validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 16.h),
                      _buildTextField(
                        controller: _bankAccountNoController,
                        label: 'Nomor Rekening',
                        hint: 'Masukkan angka tanpa spasi',
                        icon: Icons.numbers_rounded,
                        isDark: isDark,
                        keyboardType: TextInputType.number,
                        validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 16.h),
                      _buildTextField(
                        controller: _bankAccountNameController,
                        label: 'Atas Nama',
                        hint: 'Nama pemilik sesuai buku tabungan',
                        icon: Icons.person_rounded,
                        isDark: isDark,
                        validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 24.h),

                  _buildSectionCard(
                    title: 'Pengaturan Iuran',
                    subtitle: 'Atur nominal dan jadwal jatuh tempo iuran',
                    icon: Icons.receipt_long_rounded,
                    isDark: isDark,
                    children: [
                      _buildTextField(
                        controller: _contributionAmountController,
                        label: 'Nominal Iuran',
                        hint: 'Contoh: 10000',
                        icon: Icons.payments_rounded,
                        isDark: isDark,
                        prefixText: 'Rp ',
                        keyboardType: TextInputType.number,
                        validator: (v) {
                          if (v?.isEmpty ?? true) return 'Wajib diisi';
                          if (double.tryParse(v!) == null) return 'Masukkan angka valid';
                          return null;
                        },
                      ),
                      SizedBox(height: 20.h),
                      _buildDropdownField<String>(
                        value: _selectedFrequency,
                        label: 'Frekuensi Penagihan',
                        icon: Icons.update_rounded,
                        isDark: isDark,
                        items: const [
                          DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                        ],
                        onChanged: (v) {
                          setState(() {
                            _selectedFrequency = v!;
                          });
                        },
                      ),
                      SizedBox(height: 16.h),
                      _buildTextField(
                        controller: _dueDayController,
                        label: 'Tanggal/Hari Jatuh Tempo',
                        hint: 'Tanggal 1-28',
                        icon: Icons.event_rounded,
                        isDark: isDark,
                        keyboardType: TextInputType.number,
                        helperText: 'Tanggal jatuh tempo penagihan setiap bulan (maksimal 28)',
                        validator: (v) {
                          if (v?.isEmpty ?? true) return 'Wajib diisi';
                          final day = int.tryParse(v!);
                          if (day == null || day < 1 || day > 28) return 'Masukkan tanggal 1-28';
                          return null;
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
  }

  Widget _buildSectionCard({
    required String title,
    required String subtitle,
    required IconData icon,
    required bool isDark,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? AppTheme.darkSurface : AppTheme.lightSurface,
        borderRadius: BorderRadius.circular(28.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(24.w, 24.h, 24.w, 16.h),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(icon, color: AppTheme.primaryColor, size: 24.sp),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.bold),
                      ),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.sp, 
                          color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(children: children),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    required bool isDark,
    String? prefixText,
    String? helperText,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
          ),
        ),
        SizedBox(height: 8.h),
        TextFormField(
          controller: controller,
          validator: validator,
          keyboardType: keyboardType,
          style: TextStyle(fontSize: 15.sp),
          decoration: InputDecoration(
            hintText: hint,
            prefixText: prefixText,
            prefixIcon: Icon(icon, size: 20.sp),
            filled: true,
            fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16.r),
              borderSide: BorderSide.none,
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            helperText: helperText,
            helperStyle: TextStyle(fontSize: 11.sp, height: 1.2),
          ),
        ),
      ],
    );
  }

  Widget _buildDropdownField<T>({
    required T value,
    required String label,
    required IconData icon,
    required bool isDark,
    required List<DropdownMenuItem<T>> items,
    required void Function(T?) onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.bold,
            color: isDark ? AppTheme.darkTextSecondary : AppTheme.lightTextSecondary,
          ),
        ),
        SizedBox(height: 8.h),
        DropdownButtonFormField<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          style: TextStyle(fontSize: 15.sp, color: isDark ? Colors.white : Colors.black87),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, size: 20.sp),
            filled: true,
            fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(16.r),
              borderSide: BorderSide.none,
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
          ),
        ),
      ],
    );
  }


  Widget _buildPremiumSection(bool isDark) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: _isPremium 
              ? [Colors.amber.shade700, Colors.orange.shade800]
              : [Colors.grey.shade700, Colors.grey.shade900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28.r),
        boxShadow: [
          BoxShadow(
            color: (_isPremium ? Colors.orange : Colors.black).withOpacity(0.3),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  _isPremium ? Icons.stars_rounded : Icons.star_outline_rounded,
                  color: Colors.white,
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Status Premium',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15.sp,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      _isPremium ? 'Grup Aktif PRO' : 'Grup Regular',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 11.sp,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              if (_isPremium)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    _premiumPackage ?? 'PRO',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 10.sp,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 20.h),
          const Divider(color: Colors.white24),
          SizedBox(height: 16.h),
          if (_isPremium) ...[
            _buildPremiumInfoRow(
              Icons.calendar_today_rounded,
              'Masa Aktif Hingga',
              _premiumEndDate != null 
                  ? '${_premiumEndDate!.day} ${_monthNames[_premiumEndDate!.month - 1]} ${_premiumEndDate!.year}'
                  : 'Selamanya',
            ),
            SizedBox(height: 12.h),
            _buildPremiumInfoRow(
              Icons.people_alt_rounded,
              'Kapasitas Anggota',
              'Tanpa Batas (Unlimited)',
            ),
            SizedBox(height: 12.h),
            _buildPremiumInfoRow(
              Icons.verified_user_rounded,
              'Manfaat Aktif',
              'Bebas Iklan & Fitur Premium Terbuka',
            ),
          ] else
            Text(
              'Grup Gratis saat ini dibatasi maksimal 10 anggota. Upgrade ke Grup Pro untuk menambah anggota tanpa batas.',
              style: TextStyle(
                color: Colors.white.withOpacity(0.9),
                fontSize: 13.sp,
                height: 1.4,
              ),
            ),
          SizedBox(height: 20.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                _showPremiumManagementDialog();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: _isPremium ? Colors.orange.shade900 : Colors.black87,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                padding: EdgeInsets.symmetric(vertical: 14.h),
                elevation: 0,
              ),
              child: Text(
                _isPremium ? 'Kelola Langganan' : 'Upgrade ke Grup Pro',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumInfoRow(IconData icon, String label, String value) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(top: 2.h),
          child: Icon(icon, color: Colors.white60, size: 14.sp),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: TextStyle(
                color: Colors.white70, 
                fontSize: 11.sp,
                fontFamily: 'Inter', // Fallback to avoid style issues
              ),
              children: [
                TextSpan(text: '$label: '),
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    color: Colors.white, 
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  void _showPremiumManagementDialog() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.88,
        ),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
        ),
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Bottom sheet drag handle
              Center(
                child: Container(
                  margin: EdgeInsets.only(top: 12.h, bottom: 8.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white24 : Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),

              // Header with Gradient
              Container(
                width: double.infinity,
                padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 28.h),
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
                      child: Icon(Icons.workspace_premium_rounded, color: Colors.white, size: 40.sp),
                    ),
                    SizedBox(height: 14.h),
                    Text(
                      'Upgrade Grup PRO',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 6.h),
                    Text(
                      'Buka batas anggota unlimited',
                      style: TextStyle(
                        color: Colors.white.withOpacity(0.9),
                        fontSize: 13.sp,
                      ),
                    ),
                  ],
                ),
              ),

              // Benefits List
              Padding(
                padding: EdgeInsets.all(24.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Keuntungan Pakai GrupPRO:',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: isDark ? Colors.white : Colors.black87,
                      ),
                    ),
                    SizedBox(height: 16.h),
                    _buildBenefitItem(Icons.groups_rounded, 'Anggota Tanpa Batas (Bebas Limit 10 Orang)', isDark),
                    _buildBenefitItem(Icons.verified_rounded, 'Lencana "PRO" di Profil & Dashboard Grup', isDark),
                  ],
                ),
              ),

                // Current Status Section (If Premium)
                if (_isPremium)
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 8.h),
                    child: Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: _isAutoRenewing ? Colors.green.withOpacity(0.1) : Colors.orange.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(
                          color: _isAutoRenewing ? Colors.green.shade700 : Colors.orange.shade700,
                          width: 1,
                        ),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                _isAutoRenewing ? Icons.autorenew_rounded : Icons.info_outline_rounded,
                                color: _isAutoRenewing ? Colors.green.shade700 : Colors.orange.shade700,
                                size: 20.sp,
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _isAutoRenewing ? 'Langganan Aktif' : 'Langganan Akan Berakhir',
                                      style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.sp,
                                        color: _isAutoRenewing ? Colors.green.shade700 : Colors.orange.shade700,
                                      ),
                                    ),
                                    if (_premiumEndDate != null)
                                      Text(
                                        _isAutoRenewing 
                                          ? 'Perpanjangan berikutnya: ${_premiumEndDate!.day}/${_premiumEndDate!.month}/${_premiumEndDate!.year}'
                                          : 'Akses berakhir pada: ${_premiumEndDate!.day}/${_premiumEndDate!.month}/${_premiumEndDate!.year}',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: isDark ? Colors.white70 : Colors.black54,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12.h),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              onPressed: () {
                                Navigator.pop(context);
                                IAPService.instance.manageSubscription();
                              },
                              icon: Icon(Icons.settings_suggest_rounded, size: 18.sp),
                              label: const Text('Kelola Langganan'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _isAutoRenewing ? Colors.green.shade700 : Colors.orange.shade700,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 12.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                                elevation: 0,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                SizedBox(height: 16.h),

                // Dynamic IAP Options
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 24.w),
                  child: FutureBuilder<List<ProductDetails>>(
                    future: IAPService.instance.getProducts({
                      'pro_monthly',
                      'pro_yearly',
                    }),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }
                      
                      if (snapshot.hasError || !snapshot.hasData) {
                        return Center(
                          child: Text(
                            'Gagal memuat produk: ${snapshot.error}',
                            style: TextStyle(color: Colors.red, fontSize: 12.sp),
                          ),
                        );
                      }

                      final products = snapshot.data!;
                      return Column(
                        children: products.map((product) {
                          final isYearly = product.id.contains('yearly');
                          return Padding(
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: _buildPremiumOption(
                              title: product.title,
                              price: product.price,
                              isSelected: false,
                              isDark: isDark,
                              isBestValue: isYearly,
                              onTap: () {
                                Navigator.pop(context);
                                IAPService.instance.buyNonConsumable(product);
                              },
                            ),
                          );
                        }).toList(),
                      );
                    },
                  ),
                ),
                
                SizedBox(height: 24.h),
                
                // Footer
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text(
                    'Batal',
                    style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                  ),
                ),
                
                
              SizedBox(height: 16.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBenefitItem(IconData icon, String text, bool isDark) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        children: [
          Icon(icon, color: Colors.amber.shade700, size: 18.sp),
          SizedBox(width: 12.w),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 13.sp,
                color: isDark ? Colors.white70 : Colors.black54,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumOption({
    required String title,
    required String price,
    required bool isSelected,
    required bool isDark,
    required VoidCallback onTap,
    bool isBestValue = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          border: Border.all(
            color: isBestValue ? Colors.amber.shade700 : (isDark ? Colors.white12 : Colors.grey.shade300),
            width: isBestValue ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(16.r),
          color: isBestValue ? (isDark ? Colors.amber.withOpacity(0.05) : Colors.amber.shade50) : null,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14.sp,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (isBestValue) ...[
                          SizedBox(width: 8.w),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: Colors.amber.shade700,
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              'HEMAT',
                              style: TextStyle(color: Colors.white, fontSize: 9.sp, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            price,
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: isDark ? Colors.white60 : Colors.grey.shade600,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, color: Colors.amber.shade700, size: 16.sp),
          ],
        ),
      ),
    );
  }

  Future<void> _updatePremiumStatus(int days, String? package) async {
    if (!mounted) return;
    
    final isActivating = days > 0;
    final endDate = isActivating ? DateTime.now().add(Duration(days: days)) : null;
    
    setState(() {
      _isSaving = true;
      _isPremium = isActivating;
      _premiumEndDate = endDate;
      _premiumPackage = package;
    });

    try {
      await _firestoreService.updateTenantPremium(_tenantId!, {
        'isPremium': isActivating,
        'premiumEndDate': endDate != null ? Timestamp.fromDate(endDate) : null,
        'premiumPackage': package,
        'isAutoRenewing': isActivating,
      });

      await _loadTenant();
      
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(isActivating ? 'Grup berhasil diupgrade ke $package!' : 'Status Premium dinonaktifkan'),
            backgroundColor: isActivating ? AppTheme.successColor : Colors.grey.shade700,
          )
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
        await _loadTenant();
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }
}
