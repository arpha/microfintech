import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/services/ad_service.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:microfintech/services/payment_service.dart';
import 'package:microfintech/app/payment_config.dart';
import 'package:image_picker/image_picker.dart';
import 'package:microfintech/services/storage_service.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:microfintech/presentation/pages/contribution/payment_result_page.dart';

enum PaymentCategory { va, qris, wallet, manual }

class PaymentMethodOption {
  final String id;
  final String name;
  final IconData icon;
  final PaymentCategory category;
  final double fee;
  final double maintenanceFee;
  final List<String> enabledPayments;

  PaymentMethodOption({
    required this.id,
    required this.name,
    required this.icon,
    required this.category,
    required this.fee,
    this.maintenanceFee = 1000,
    required this.enabledPayments,
  });
}

class SubmitPaymentPage extends StatefulWidget {
  final List<String> contributionIds;
  final String tenantId;

  const SubmitPaymentPage({
    super.key,
    required this.contributionIds,
    required this.tenantId,
  });

  @override
  State<SubmitPaymentPage> createState() => _SubmitPaymentPageState();
}

class _SubmitPaymentPageState extends State<SubmitPaymentPage> {
  final _firestoreService = FirestoreService();
  final _paymentService = PaymentService();
  final _storageService = StorageService();
  
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  List<ContributionModel> _contributions = [];
  TenantModel? _tenant;
  bool _isLoading = true;
  bool _isSubmitting = false;
  XFile? _paymentProofFile;

  final List<PaymentMethodOption> _paymentMethods = [
    PaymentMethodOption(
      id: 'manual',
      name: 'Cash / Transfer Manual',
      icon: Icons.payments_rounded,
      category: PaymentCategory.manual,
      fee: 0,
      maintenanceFee: 0,
      enabledPayments: [],
    ),
    PaymentMethodOption(
      id: 'va',
      name: 'Virtual Account',
      icon: Icons.account_balance_rounded,
      category: PaymentCategory.va,
      fee: 4500,
      maintenanceFee: 1000,
      enabledPayments: ['bca_va', 'bni_va', 'bri_va', 'permata_va', 'other_va'],
    ),
    PaymentMethodOption(
      id: 'qris',
      name: 'QRIS',
      icon: Icons.qr_code_2_rounded,
      category: PaymentCategory.qris,
      fee: 0.007,
      maintenanceFee: 1000,
      enabledPayments: ['qris'],
    ),
    PaymentMethodOption(
      id: 'wallet',
      name: 'E-Wallet (Gopay/Dana/Dll)',
      icon: Icons.account_balance_wallet_rounded,
      category: PaymentCategory.wallet,
      fee: 2500,
      maintenanceFee: 1000,
      enabledPayments: ['gopay', 'shopeepay'],
    ),
  ];

  late PaymentMethodOption _selectedMethod;

  double get _baseAmount => _contributions.fold<double>(0, (sum, c) => sum + c.totalAmount);

  double get _calculatedFee {
    if (_selectedMethod.category == PaymentCategory.manual) {
      return 0;
    }
    double methodFee = 0;
    if (_selectedMethod.category == PaymentCategory.qris) {
      methodFee = _baseAmount * _selectedMethod.fee;
    } else {
      methodFee = _selectedMethod.fee;
    }
    return methodFee + _selectedMethod.maintenanceFee;
  }

  double get _totalPaymentAmount => _baseAmount + _calculatedFee;

  @override
  void initState() {
    super.initState();
    _selectedMethod = _paymentMethods[0];
    _loadData();
  }

  Future<void> _pickProofImage() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final picker = ImagePicker();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, MediaQuery.of(context).padding.bottom + 20.h),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(0, -6),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(10.r),
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                'Pilih Sumber Bukti Pembayaran',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
              SizedBox(height: 20.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  // Camera option
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        Navigator.pop(context);
                        final image = await picker.pickImage(
                          source: ImageSource.camera,
                          imageQuality: 80,
                        );
                        if (image != null) {
                          setState(() {
                            _paymentProofFile = image;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        decoration: BoxDecoration(
                          color: Colors.blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: Colors.blue.withOpacity(0.3)),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.camera_alt_rounded, color: Colors.blue.shade700, size: 30.sp),
                            SizedBox(height: 8.h),
                            Text(
                              'Kamera',
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.blue.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  // Gallery option
                  Expanded(
                    child: InkWell(
                      onTap: () async {
                        Navigator.pop(context);
                        final image = await picker.pickImage(
                          source: ImageSource.gallery,
                          imageQuality: 80,
                        );
                        if (image != null) {
                          setState(() {
                            _paymentProofFile = image;
                          });
                        }
                      },
                      borderRadius: BorderRadius.circular(16.r),
                      child: Container(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        decoration: BoxDecoration(
                          color: Colors.purple.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(color: Colors.purple.withOpacity(0.3)),
                        ),
                        child: Column(
                          children: [
                            Icon(Icons.photo_library_rounded, color: Colors.purple.shade700, size: 30.sp),
                            SizedBox(height: 8.h),
                            Text(
                              'Galeri',
                              style: TextStyle(
                                fontSize: 13.5.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.purple.shade800,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _startPayment() async {
    if (_selectedMethod.category == PaymentCategory.manual) {
      if (_paymentProofFile == null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Wajib mengunggah bukti transfer terlebih dahulu'),
            backgroundColor: Colors.orange,
          ),
        );
        return;
      }
    }

    setState(() => _isSubmitting = true);

    try {
      final user = FirebaseAuth.instance.currentUser;
      if (user == null) throw 'User not authenticated';

      final totalAmount = _totalPaymentAmount;
      
      // Generate Order ID (Format: KAS-[Timestamp])
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final orderId = 'KAS-$timestamp';

      // 0. Get Current Member Info
      final member = await _firestoreService.getMemberByUserId(widget.tenantId, user.uid);
      if (member == null) throw 'Data anggota tidak ditemukan';

      // Handling Manual Payment (Upload Proof to Storage & Submit to Firestore)
      if (_selectedMethod.category == PaymentCategory.manual) {
        final proofUrl = await _storageService.uploadFile(
          destination: 'tenants/${widget.tenantId}/public/proofs/$orderId.jpg',
          xFile: _paymentProofFile,
          metadata: {'uploaderId': user.uid},
        );

        if (widget.contributionIds.length == 1) {
          await _firestoreService.submitPayment(
            widget.tenantId,
            widget.contributionIds.first,
            proofUrl,
          );
        } else {
          await _firestoreService.submitBulkPayment(
            widget.tenantId,
            widget.contributionIds,
            proofUrl,
          );
        }

        if (mounted) {
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (context) => PaymentSuccessPage(
                orderId: orderId,
                amount: totalAmount,
              ),
            ),
          );
        }
        return;
      }

      // 1. Save Order Mapping to Firestore (Gateway payment)
      await _firestoreService.createPaymentOrder(
        tenantId: widget.tenantId,
        orderId: orderId,
        contributionIds: widget.contributionIds,
        totalAmount: totalAmount,
        baseAmount: _baseAmount,
        serviceFee: _calculatedFee - _selectedMethod.maintenanceFee,
        maintenanceFee: _selectedMethod.maintenanceFee,
        paymentMethodId: _selectedMethod.id,
        memberId: member.id,
        memberName: member.name,
      );

      // 2. Get Snap Token
      final token = await _paymentService.getSnapToken(
        orderId: orderId,
        amount: totalAmount,
        customerName: user.displayName ?? 'Customer',
        customerEmail: user.email ?? '',
        enabledPayments: _selectedMethod.enabledPayments,
      );

      if (token == null) {
        throw 'Gagal mendapatkan token pembayaran';
      }

      if (mounted) {
        final result = await Navigator.push<bool>(
          context,
          MaterialPageRoute(
            builder: (context) => PaymentWebViewPage(
              url: _paymentService.getSnapUrl(token),
              orderId: orderId,
            ),
          ),
        );

        if (mounted) {
          if (result == true) {
            Navigator.pushReplacement(
              context,
              MaterialPageRoute(
                builder: (context) => PaymentSuccessPage(
                  orderId: orderId,
                  amount: totalAmount,
                ),
              ),
            );
          } else {
            Navigator.push(
              context,
              MaterialPageRoute(
                builder: (context) => PaymentFailurePage(
                  orderId: orderId,
                ),
              ),
            );
          }
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
      );
    }

    if (_contributions.isEmpty || _tenant == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Konfirmasi Pembayaran')),
        body: const Center(child: Text('Data tidak ditemukan')),
      );
    }

    final config = _tenant!.config;

    final totalAmount = _contributions.fold<double>(0, (sum, c) => sum + c.totalAmount);
    final isBulk = _contributions.length > 1;
    // No more unique code
    final paymentAmount = totalAmount; 
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Konfirmasi Pembayaran'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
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
                colors: [Colors.blue.shade900, Colors.blue.shade600],
                begin: Alignment.topCenter,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(bottom: Radius.circular(32.r)),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -60.h,
                  right: -60.w,
                  child: Container(
                    width: 250.w,
                    height: 250.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 40.h,
                  left: -40.w,
                  child: Container(
                    width: 150.w,
                    height: 150.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Content
          SafeArea(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 40.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Column(
                      children: [
                        Text(
                          'Total Transfer',
                          style: TextStyle(
                            color: Colors.white70,
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              'Rp',
                              style: TextStyle(
                                color: Colors.white70,
                                fontSize: 20.sp,
                                fontWeight: FontWeight.bold,
                                height: 1.5,
                              ),
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              _formatNumber(_totalPaymentAmount),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 36.sp,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -1,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 8.h),
                         // Removed Unique Code UI
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 32.h),

                  // Metode Pembayaran
                  Text(
                    'Pilih Metode Pembayaran',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.grey[800],
                    ),
                  ),
                  SizedBox(height: 12.h),
                  ..._paymentMethods.map((method) {
                    final isDisabled = method.category != PaymentCategory.manual;
                    final isSelected = !isDisabled && _selectedMethod.id == method.id;

                    return Padding(
                      padding: EdgeInsets.only(bottom: 12.h),
                      child: InkWell(
                        onTap: isDisabled 
                            ? () {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Metode ${method.name} akan segera tersedia!'),
                                    backgroundColor: Colors.blue.shade700,
                                    duration: const Duration(seconds: 2),
                                  ),
                                );
                              }
                            : () => setState(() => _selectedMethod = method),
                        borderRadius: BorderRadius.circular(20.r),
                        child: Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: isDisabled
                                ? (isDark ? Colors.white.withOpacity(0.02) : Colors.grey.shade50)
                                : (isSelected 
                                    ? AppTheme.primaryColor.withOpacity(isDark ? 0.2 : 0.05) 
                                    : (isDark ? Colors.white.withOpacity(0.05) : Colors.white)),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: isSelected 
                                  ? AppTheme.primaryColor 
                                  : (isDark ? Colors.white10 : Colors.grey.shade200),
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(10.w),
                                decoration: BoxDecoration(
                                  color: isDisabled
                                      ? Colors.grey.withOpacity(0.1)
                                      : (isSelected ? AppTheme.primaryColor : Colors.grey.withOpacity(0.1)),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(
                                  method.icon, 
                                  color: isDisabled
                                      ? Colors.grey.shade400
                                      : (isSelected ? Colors.white : Colors.grey),
                                  size: 20.sp,
                                ),
                              ),
                              SizedBox(width: 16.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Flexible(
                                          child: Text(
                                            method.name,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 14.sp,
                                              color: isDisabled
                                                  ? (isDark ? Colors.grey.shade500 : Colors.grey.shade500)
                                                  : (isDark ? Colors.white : Colors.black87),
                                            ),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                        ),
                                        if (isDisabled) ...[
                                          SizedBox(width: 8.w),
                                          Container(
                                            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                            decoration: BoxDecoration(
                                              color: Colors.amber.shade700.withOpacity(0.15),
                                              borderRadius: BorderRadius.circular(6.r),
                                              border: Border.all(
                                                color: Colors.amber.shade600.withOpacity(0.4),
                                                width: 0.8,
                                              ),
                                            ),
                                            child: Text(
                                              'Fitur segera tersedia',
                                              style: TextStyle(
                                                fontSize: 10.sp,
                                                fontWeight: FontWeight.w600,
                                                color: Colors.amber.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      isDisabled
                                          ? 'Belum dapat digunakan saat ini'
                                          : ((_selectedMethod.id == method.id && method.category == PaymentCategory.qris) || (method.category == PaymentCategory.qris)
                                              ? 'Biaya: ${(method.fee * 100).toStringAsFixed(1)}%' 
                                              : 'Biaya: ${_formatNumber(method.fee)}'),
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: isDisabled
                                            ? (isDark ? Colors.grey.shade600 : Colors.grey.shade400)
                                            : Colors.grey,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (isSelected)
                                Icon(Icons.check_circle_rounded, color: AppTheme.primaryColor, size: 24.sp),
                              if (isDisabled)
                                Icon(Icons.lock_clock_rounded, color: Colors.grey.shade400, size: 20.sp),
                            ],
                          ),
                        ),
                      ),
                    );
                  }).toList(),

                  // If Manual Payment, display Destination Account Card & Upload Proof UI
                  if (_selectedMethod.category == PaymentCategory.manual) ...[
                    SizedBox(height: 16.h),
                    Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.blue.withOpacity(0.1) : Colors.blue.shade50,
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: Colors.blue.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.account_balance_outlined, color: Colors.blue.shade700, size: 20.sp),
                              SizedBox(width: 8.w),
                              Text(
                                'Rekening Tujuan Transfer',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.blue.shade900,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 12.h),
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.black26 : Colors.white,
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Bank', style: TextStyle(color: Colors.grey[600], fontSize: 13.sp)),
                                    Text(
                                      config.bankName ?? 'Bank Kas Paguyuban',
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp),
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8.h),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('No. Rekening', style: TextStyle(color: Colors.grey[600], fontSize: 13.sp)),
                                    Row(
                                      children: [
                                        Text(
                                          config.bankAccountNo ?? 'Hubungi Pengurus',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15.sp,
                                            color: AppTheme.primaryColor,
                                          ),
                                        ),
                                        if (config.bankAccountNo != null) ...[
                                          SizedBox(width: 6.w),
                                          InkWell(
                                            onTap: () {
                                              Clipboard.setData(ClipboardData(text: config.bankAccountNo!));
                                              ScaffoldMessenger.of(context).showSnackBar(
                                                const SnackBar(content: Text('No. Rekening berhasil disalin')),
                                              );
                                            },
                                            child: Icon(Icons.copy_rounded, size: 16.sp, color: AppTheme.primaryColor),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8.h),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text('Atas Nama', style: TextStyle(color: Colors.grey[600], fontSize: 13.sp)),
                                    Text(
                                      config.bankAccountName ?? _tenant!.name,
                                      style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 16.h),
                          Text(
                            'Unggah Bukti Transfer / Bayar',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          SizedBox(height: 8.h),
                          InkWell(
                            onTap: _pickProofImage,
                            borderRadius: BorderRadius.circular(14.r),
                            child: Container(
                              width: double.infinity,
                              padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 12.w),
                              decoration: BoxDecoration(
                                color: isDark ? Colors.white10 : Colors.white,
                                borderRadius: BorderRadius.circular(14.r),
                                border: Border.all(
                                  color: _paymentProofFile != null ? Colors.green : Colors.grey.shade400,
                                  style: _paymentProofFile != null ? BorderStyle.solid : BorderStyle.none,
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    _paymentProofFile != null ? Icons.check_circle_rounded : Icons.cloud_upload_rounded,
                                    color: _paymentProofFile != null ? Colors.green : AppTheme.primaryColor,
                                    size: 24.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      _paymentProofFile != null
                                          ? 'Bukti Terpilih: ${_paymentProofFile!.name}'
                                          : 'Pilih Foto Bukti Transfer',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: FontWeight.w600,
                                        color: _paymentProofFile != null ? Colors.green.shade700 : AppTheme.primaryColor,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  SizedBox(height: 24.h),
                  
                  // Detail Pembayaran
                  Text(
                    'Rincian Pembayaran',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : Colors.grey[800],
                    ),
                  ),
                  SizedBox(height: 12.h),

                  Container(
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
                      boxShadow: isDark ? [] : [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.03),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      children: [
                        if (isBulk) ...[
                          Padding(
                            padding: EdgeInsets.all(16.w),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(8.w),
                                  decoration: BoxDecoration(
                                    color: Colors.blue.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Icon(Icons.copy_all_rounded, color: Colors.blue, size: 16.sp),
                                ),
                                SizedBox(width: 12.w),
                                Text(
                                  '${_contributions.length} Tagihan Dipilih',
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.sp,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade100),
                          ListView.separated(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _contributions.length,
                            separatorBuilder: (context, index) => Divider(
                              height: 1, 
                              color: isDark ? Colors.white10 : Colors.grey.shade50,
                              indent: 16.w, 
                              endIndent: 16.w
                            ),
                            itemBuilder: (context, index) {
                              final c = _contributions[index];
                              return Padding(
                                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      _formatPeriod(c.periodDate),
                                      style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                                    ),
                                    Text(
                                      currencyFormat.format(c.totalAmount),
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 14.sp,
                                        color: isDark ? Colors.white : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
                        ] else ...[
                          Padding(
                            padding: EdgeInsets.all(16.w),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Periode', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600])),
                                Text(
                                  _formatPeriod(_contributions.first.periodDate),
                                  style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                                ),
                              ],
                            ),
                          ),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 16.w),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text('Nominal', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600])),
                                Text(
                                  currencyFormat.format(totalAmount),
                                  style: TextStyle(fontWeight: FontWeight.bold, color: isDark ? Colors.white : Colors.black87),
                                ),
                              ],
                            ),
                          ),
                          SizedBox(height: 16.h),
                        ],
                        
                        Padding(
                          padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Biaya Layanan', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600])),
                              Text(
                                currencyFormat.format(_calculatedFee - _selectedMethod.maintenanceFee),
                                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Biaya Pemeliharaan', style: TextStyle(color: isDark ? Colors.grey[400] : Colors.grey[600])),
                              Text(
                                currencyFormat.format(_selectedMethod.maintenanceFee),
                                style: TextStyle(color: isDark ? Colors.white : Colors.black87),
                              ),
                            ],
                          ),
                        ),
                        
                        Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200),
                        
                        Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.black26 : Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Total Pembayaran',
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white70 : Colors.grey[800],
                                ),
                              ),
                              Text(
                                currencyFormat.format(_totalPaymentAmount),
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Rejection Warning
                  if (_contributions.any((c) => c.isRejected && c.rejectReason != null)) ...[
                    SizedBox(height: 20.h),
                    Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(Icons.error_outline_rounded, color: Colors.red, size: 20.sp),
                              SizedBox(width: 8.w),
                              Text(
                                'Catatan Penolakan Sebelumnya:',
                                style: TextStyle(
                                  color: Colors.red[800],
                                  fontWeight: FontWeight.bold,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          ..._contributions
                              .where((c) => c.isRejected && c.rejectReason != null)
                              .map((c) => Padding(
                                padding: EdgeInsets.only(bottom: 4.h, left: 28.w),
                                child: Text(
                                  '• ${_formatPeriod(c.periodDate)}: ${c.rejectReason}',
                                  style: TextStyle(color: Colors.red[700], fontSize: 13.sp),
                                ),
                              )),
                        ],
                      ),
                    ),
                  ],

                  SizedBox(height: 16.h),

                  // Native Ad
                  NativeAdWidget(),

                  SizedBox(height: 16.h),
                  
                  SizedBox(height: 24.h),

                  SizedBox(height: 40.h),

                   // Pay Button
                  Container(
                    width: double.infinity,
                    height: 56.h,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16.r),
                      gradient: !_isSubmitting
                          ? LinearGradient(
                              colors: [Colors.blue.shade600, Colors.blue.shade800],
                            )
                          : null,
                      color: _isSubmitting ? Colors.grey : null,
                      boxShadow: [
                        if (!_isSubmitting)
                          BoxShadow(
                            color: Colors.blue.withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _startPayment,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                      ),
                      child: _isSubmitting
                          ? SizedBox(
                              width: 24.w,
                              height: 24.w,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Text(
                              _selectedMethod.category == PaymentCategory.manual
                                  ? 'Kirim Bukti Pembayaran'
                                  : 'Bayar Sekarang',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                                letterSpacing: 0.5,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Future<void> _loadData() async {
    try {
      final tenant = await _firestoreService.getTenant(widget.tenantId);
      
      final List<Future<ContributionModel?>> futures = widget.contributionIds.map((id) => 
        _firestoreService.getContribution(widget.tenantId, id)
      ).toList();
      
      final results = await Future.wait(futures);
      final contributions = results.whereType<ContributionModel>().toList();
      
      // Sort by periodDate
      contributions.sort((a, b) => a.periodDate.compareTo(b.periodDate));

      if (mounted) {
        setState(() {
          _contributions = contributions;
          _tenant = tenant;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
         setState(() => _isLoading = false);
         ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Error loading data: $e')),
         );
      }
    }
  }

  String _formatNumber(num number) {
    return NumberFormat.decimalPattern('id').format(number);
  }

  String _formatPeriod(DateTime date) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }
}

class PaymentWebViewPage extends StatefulWidget {
  final String url;
  final String orderId;

  const PaymentWebViewPage({super.key, required this.url, required this.orderId});

  @override
  State<PaymentWebViewPage> createState() => _PaymentWebViewPageState();
}

class _PaymentWebViewPageState extends State<PaymentWebViewPage> {
  late final WebViewController _controller;
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (url) => setState(() => _isLoading = true),
          onPageFinished: (url) => setState(() => _isLoading = false),
          onNavigationRequest: (request) {
            if (request.url.startsWith(PaymentConfig.successUrl)) {
              Navigator.pop(context, true);
              return NavigationDecision.prevent;
            }
            if (request.url.startsWith(PaymentConfig.failureUrl) || 
                request.url.startsWith(PaymentConfig.pendingUrl)) {
              Navigator.pop(context, false);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.url));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pembayaran Midtrans'),
        leading: IconButton(
          icon: const Icon(Icons.close),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_isLoading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
