import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:microfintech/services/ad_service.dart';

class PendingPaymentsPage extends StatefulWidget {
  const PendingPaymentsPage({super.key});

  @override
  State<PendingPaymentsPage> createState() => _PendingPaymentsPageState();
}

class _PendingPaymentsPageState extends State<PendingPaymentsPage> {
  final _firestoreService = FirestoreService();
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  String? _tenantId;
  UserModel? _currentUser;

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
      
      if (tenantId != null) {
        final user = await _firestoreService.getCurrentUser(tenantId, uid);
        if (mounted) {
          setState(() {
            _tenantId = tenantId;
            _currentUser = user;
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null || _currentUser == null) {
      return Scaffold(
        body: Center(
          child: CircularProgressIndicator(color: AppTheme.primaryColor),
        ),
      );
    }

    if (!RoleService(_currentUser).canConfirmPayments) {
      return Scaffold(
        appBar: AppBar(title: const Text('Verifikasi Pembayaran')),
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.lock_person_rounded, size: 80.sp, color: Colors.grey[300]),
              SizedBox(height: 16.h),
              Text(
                'Akses Terbatas',
                style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold, color: Colors.grey[800]),
              ),
              SizedBox(height: 8.h),
              Text(
                'Hanya Bendahara yang dapat memproses pembayaran',
                style: TextStyle(color: Colors.grey[600]),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Verifikasi Pembayaran'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          // Premium Header Background (Same as Dashboard Kas)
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
                  top: -50.h,
                  right: -50.w,
                  child: Container(
                    width: 200.w,
                    height: 200.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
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
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          StreamBuilder<List<ContributionModel>>(
            stream: _firestoreService.getPendingPaymentsStream(_tenantId!),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator(color: Colors.white));
              }

              final payments = snapshot.data ?? [];

              if (payments.isEmpty) {
                final isDark = Theme.of(context).brightness == Brightness.dark;
                return Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: EdgeInsets.all(24.w),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withOpacity(0.1) : AppTheme.primaryColor.withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.check_circle_rounded,
                          size: 64.sp,
                          color: isDark ? Colors.white.withOpacity(0.5) : AppTheme.primaryColor,
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Text(
                        'Semua Beres!',
                        style: TextStyle(
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white : Colors.grey[800],
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        'Tidak ada pembayaran yang perlu diverifikasi',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: isDark ? Colors.white.withOpacity(0.8) : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                );
              }

              final groupedPayments = _groupPayments(payments);

              return CustomScrollView(
                physics: const BouncingScrollPhysics(),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(16.w, 110.h, 16.w, 16.h),
                    sliver: SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final group = groupedPayments[index];
                          return _PaymentGroupCard(
                            group: group,
                            currencyFormat: currencyFormat,
                            onApprove: () => _showApproveDialog(group),
                            onReject: () => _showRejectDialog(group),
                          );
                        },
                        childCount: groupedPayments.length,
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  List<_PaymentGroup> _groupPayments(List<ContributionModel> payments) {
    final groups = <_PaymentGroup>[];
    
    // Group by memberId first
    final byMember = groupBy(payments, (ContributionModel p) => p.memberId);
    
    byMember.forEach((memberId, memberPayments) {
      // Group by exact submittedAt timestamp (bucket payments have identical submittedAt)
      final bySubmittedAt = groupBy(memberPayments, (ContributionModel p) => 
          p.submittedAt?.millisecondsSinceEpoch ?? 0);
      
      bySubmittedAt.forEach((timestamp, batch) {
        if (batch.isNotEmpty) {
          _addGroupFromBatch(groups, batch);
        }
      });
    });

    // Sort by submittedAt desc (newest first)
    groups.sort((a, b) => (b.submittedAt ?? DateTime.now()).compareTo(a.submittedAt ?? DateTime.now()));

    return groups;
  }
  
  void _addGroupFromBatch(List<_PaymentGroup> groups, List<ContributionModel> batch) {
    if (batch.isEmpty) return;
    
    // We take the proof URL from the first item since they are bulk updated
    final proofUrl = batch.first.paymentProofUrl;

    groups.add(_PaymentGroup(
      items: batch,
      uniqueCode: 0, // Eliminated
      memberName: batch.first.memberName,
      submittedAt: batch.first.submittedAt,
      paymentProofUrl: proofUrl,
    ));
  }

  // _showProofDialog removed - no longer needed since we don't use payment proof

  String _formatPeriod(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 
                    'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${months[date.month - 1]} ${date.year}';
  }

  void _showApproveDialog(_PaymentGroup group) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.2),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Premium Success Header
              Container(
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green.shade600, Colors.green.shade900],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      child: Icon(Icons.verified_rounded, color: Colors.white, size: 28.sp),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Konfirmasi',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          Text(
                            'Verifikasi pembayaran ${group.memberName}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.8),
                              fontSize: 12.sp,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Content
              Padding(
                padding: EdgeInsets.all(24.w),
                child: Column(
                  children: [
                    // Detail Card
                    Container(
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(Icons.receipt_long_rounded, size: 18.sp, color: Colors.grey[600]),
                              SizedBox(width: 8.w),
                              Text('Detail Tagihan', style: TextStyle(fontSize: 13.sp, color: Colors.grey[600], fontWeight: FontWeight.bold)),
                            ],
                          ),
                          SizedBox(height: 12.h),
                          
                          // List of periods (up to 3)
                          ...group.items.take(3).map((item) => Padding(
                            padding: EdgeInsets.only(bottom: 8.h),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  _formatPeriod(item.periodDate),
                                  style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
                                ),
                                Text(
                                  currencyFormat.format(item.totalAmount),
                                  style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white70 : Colors.grey[800]),
                                ),
                              ],
                            ),
                          )),
                          
                          if (group.items.length > 3)
                            Padding(
                              padding: EdgeInsets.only(top: 4.h),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    '+ ${group.items.length - 3} periode lainnya',
                                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[500], fontStyle: FontStyle.italic),
                                  ),
                                ],
                              ),
                            ),
                            
                          Divider(height: 24.h),
                          
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Total Transfer', style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
                              Text(
                                currencyFormat.format(group.totalAmount),
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.primaryColor,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    
                    SizedBox(height: 24.h),

                    Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: () => Navigator.pop(context),
                            style: TextButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                            ),
                            child: Text(
                              'Batal',
                              style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(colors: [Colors.green.shade600, Colors.green.shade800]),
                              borderRadius: BorderRadius.circular(14.r),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.green.withOpacity(0.3),
                                  blurRadius: 8,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: ElevatedButton(
                              onPressed: () async {
                                Navigator.pop(context);
                                await _approveBulk(group);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: Text(
                                'Verifikasi',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14.sp,
                                ),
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
  }

  void _showRejectDialog(_PaymentGroup group) {
    final reasonController = TextEditingController();
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          decoration: BoxDecoration(
            color: Theme.of(context).cardColor,
            borderRadius: BorderRadius.circular(28.r),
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
              children: [
               // Premium Reject Header
                Container(
                  padding: EdgeInsets.all(24.w),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [Colors.red.shade600, Colors.red.shade900],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: Icon(Icons.warning_rounded, color: Colors.white, size: 28.sp),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Tolak Pembayaran',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Kembalikan status tagihan',
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 12.sp,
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
                    children: [
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(color: Colors.orange.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline_rounded, color: Colors.orange[800], size: 20.sp),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                '${group.items.length} item iuran akan dikembalikan ke status "Belum Bayar".',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.orange[900],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20.h),
                      
                      TextField(
                        controller: reasonController,
                        maxLines: 3,
                        style: TextStyle(fontSize: 14.sp),
                        decoration: InputDecoration(
                          labelText: 'Alasan Penolakan',
                          hintText: 'Contoh: Bukti transfer tidak sesuai...',
                          alignLabelWithHint: true,
                          filled: true,
                          fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: BorderSide(color: Colors.grey.withOpacity(0.2)),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: BorderSide(color: Colors.grey.withOpacity(0.1)),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(16.r),
                            borderSide: BorderSide(color: Colors.red.shade300, width: 1.5),
                          ),
                        ),
                      ),
                      SizedBox(height: 24.h),

                      Row(
                        children: [
                          Expanded(
                            child: TextButton(
                              onPressed: () => Navigator.pop(context),
                              style: TextButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: Text(
                                'Batal',
                                style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.bold),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [Colors.red.shade600, Colors.red.shade800]),
                                borderRadius: BorderRadius.circular(14.r),
                                boxShadow: [
                                  BoxShadow(
                                    color: Colors.red.withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: () async {
                                  if (reasonController.text.trim().isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(content: Text('Masukkan alasan penolakan')),
                                    );
                                    return;
                                  }
                                  Navigator.pop(context);
                                  await _rejectBulk(group, reasonController.text.trim());
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  padding: EdgeInsets.symmetric(vertical: 14.h),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                                ),
                                child: Text(
                                  'Tolak',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 14.sp,
                                  ),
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
      ),
    );
  }

  Future<void> _approveBulk(_PaymentGroup group) async {
    try {
      final ids = group.items.map((i) => i.id).toList();
      await _firestoreService.approveBulkPayment(
        _tenantId!,
        ids,
        _currentUser?.id ?? '',
      );

      // Show Interstitial Ad
      await AdService.instance.showInterstitialAd();

      // Send WhatsApp confirmation
      try {
        // Get member phone from first item's memberId
        final memberId = group.items.first.memberId;
        final member = await _firestoreService.getMember(_tenantId!, memberId);
        final memberPhone = member?.phone;

        if (memberPhone != null && memberPhone.isNotEmpty) {
          // Build period list
          final periods = group.items.map((i) => _formatPeriod(i.periodDate)).toList();
          final totalAmount = group.totalAmount + group.uniqueCode;

          // Call Cloud Function
          final callable = FirebaseFunctions.instanceFor(region: 'asia-southeast1')
              .httpsCallable('sendPaymentConfirmation');
          
          await callable.call({
            'tenantId': _tenantId,
            'memberName': group.memberName,
            'memberPhone': memberPhone,
            'periods': periods,
            'totalAmount': group.totalAmount.toInt(),
            'uniqueCode': 0, // Ignored
            'approvedBy': _currentUser?.name ?? 'Admin',
          });
          debugPrint('WA confirmation sent to ${group.memberName}');
        }
      } catch (waError) {
        // Don't fail the approval if WA fails
        debugPrint('Failed to send WA confirmation: $waError');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pembayaran ${group.memberName} berhasil diapprove'),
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

  Future<void> _rejectBulk(_PaymentGroup group, String reason) async {
    try {
      final ids = group.items.map((i) => i.id).toList();
      await _firestoreService.rejectBulkPayment(
        _tenantId!,
        ids,
        _currentUser?.id ?? '',
        reason,
      );

      // Send WhatsApp rejection notification
      try {
        // Get member phone from first item's memberId
        final memberId = group.items.first.memberId;
        final member = await _firestoreService.getMember(_tenantId!, memberId);
        final memberPhone = member?.phone;

        if (memberPhone != null && memberPhone.isNotEmpty) {
          // Build period list
          final periods = group.items.map((i) => _formatPeriod(i.periodDate)).toList();
          final totalAmount = group.totalAmount + group.uniqueCode;

          // Call Cloud Function
          final callable = FirebaseFunctions.instanceFor(region: 'asia-southeast1')
              .httpsCallable('sendPaymentRejection');
          
          await callable.call({
            'tenantId': _tenantId,
            'memberName': group.memberName,
            'memberPhone': memberPhone,
            'periods': periods,
            'totalAmount': group.totalAmount.toInt(),
            'uniqueCode': 0, // Ignored
            'rejectionReason': reason,
            'rejectedBy': _currentUser?.name ?? 'Admin',
          });
          debugPrint('WA rejection sent to ${group.memberName}');
        }
      } catch (waError) {
        // Don't fail the rejection if WA fails
        debugPrint('Failed to send WA rejection: $waError');
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Pembayaran ${group.memberName} ditolak'),
            backgroundColor: Colors.orange,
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

class _PaymentGroup {
  final List<ContributionModel> items;
  final int uniqueCode;
  final String memberName;
  final DateTime? submittedAt;
  final String? paymentProofUrl;

  _PaymentGroup({
    required this.items, 
    required this.uniqueCode,
    required this.memberName,
    this.submittedAt,
    this.paymentProofUrl,
  });

  double get totalAmount => items.fold(0, (sum, i) => sum + i.totalAmount);
}

class _PaymentGroupCard extends StatelessWidget {
  final _PaymentGroup group;
  final NumberFormat currencyFormat;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PaymentGroupCard({
    required this.group,
    required this.currencyFormat,
    required this.onApprove,
    required this.onReject,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final hasProof = group.paymentProofUrl != null && group.paymentProofUrl!.isNotEmpty;

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(24.r),
        border: Border.all(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: Column(
          children: [
            // Status Banner
            Container(
              height: 4.h,
              width: double.infinity,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.orange.shade600],
                ),
              ),
            ),
            
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 48.w,
                        height: 48.w,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: Center(
                          child: Text(
                            group.memberName.isNotEmpty
                                ? group.memberName[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: AppTheme.primaryColor,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 14.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              group.memberName,
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                letterSpacing: -0.2,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Row(
                              children: [
                                Icon(Icons.calendar_month_rounded, size: 14.sp, color: Colors.grey[500]),
                                SizedBox(width: 4.w),
                                Text(
                                  '${group.items.length} Periode Tagihan',
                                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                       // Label Setoran dihapus agar lebih bersih atau bisa dipertahankan
                    ],
                  ),
                  
                  SizedBox(height: 20.h),
                  
                  // Bukti Transfer Thumbnail
                  if (hasProof) ...[
                    GestureDetector(
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => Scaffold(
                              backgroundColor: Colors.black,
                              appBar: AppBar(
                                backgroundColor: Colors.transparent,
                                elevation: 0,
                                leading: Container(
                                  margin: EdgeInsets.all(8.w),
                                  decoration: const BoxDecoration(
                                    color: Colors.black45,
                                    shape: BoxShape.circle,
                                  ),
                                  child: IconButton(
                                    icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
                                    onPressed: () => Navigator.pop(context),
                                    padding: EdgeInsets.zero,
                                  ),
                                ),
                              ),
                              extendBodyBehindAppBar: true,
                              body: Center(
                                child: InteractiveViewer(
                                  minScale: 0.5,
                                  maxScale: 4.0,
                                  clipBehavior: Clip.none,
                                  child: CachedNetworkImage(
                                    imageUrl: group.paymentProofUrl!,
                                    fit: BoxFit.contain,
                                    placeholder: (context, url) => const Center(
                                      child: CircularProgressIndicator(color: Colors.white),
                                    ),
                                    errorWidget: (context, url, error) => Column(
                                      mainAxisAlignment: MainAxisAlignment.center,
                                      children: [
                                        Icon(Icons.broken_image_rounded, color: Colors.white54, size: 48.sp),
                                        SizedBox(height: 12.h),
                                        Text('Gagal memuat gambar', style: TextStyle(color: Colors.white54, fontSize: 14.sp)),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      },
                      child: Container(
                        height: 200.h,
                        width: double.infinity,
                        margin: EdgeInsets.only(bottom: 20.h),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16.r),
                          color: Colors.grey.shade100,
                          image: DecorationImage(
                            image: CachedNetworkImageProvider(group.paymentProofUrl!),
                            fit: BoxFit.cover,
                          ),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Container(
                           decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16.r),
                            color: Colors.black12,
                          ),
                          child: Center(
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: const BoxDecoration(
                                color: Colors.black45,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(Icons.zoom_in_rounded, color: Colors.white, size: 32.sp),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ] else ...[
                     Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(12.w),
                        margin: EdgeInsets.only(bottom: 20.h),
                        decoration: BoxDecoration(
                          color: Colors.red.withOpacity(0.05),
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(color: Colors.red.withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.broken_image_outlined, color: Colors.red, size: 20.sp),
                            SizedBox(width: 8.w),
                            Text(
                              'Tidak ada bukti transfer',
                              style: TextStyle(color: Colors.red[800], fontSize: 13.sp),
                            ),
                          ],
                        ),
                     ),
                  ],

                  // Total Card
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100),
                    ),
                    child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'TOTAL SETORAN',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.grey[500],
                              letterSpacing: 0.8,
                            ),
                          ),
                          Text(
                            currencyFormat.format(group.totalAmount),
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w900,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                  ),
                  
                  SizedBox(height: 20.h),

                  Row(
                    children: [
                      Expanded(
                        child: TextButton.icon(
                          onPressed: onReject,
                          icon: Icon(Icons.close_rounded, size: 18.sp),
                          label: const Text('Tolak'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red.shade600,
                            padding: EdgeInsets.symmetric(vertical: 14.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                              side: BorderSide(color: Colors.red.withOpacity(0.2)),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        flex: 2,
                        child: Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.green.shade600, Colors.green.shade800],
                            ),
                            borderRadius: BorderRadius.circular(14.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.green.withOpacity(0.2),
                                blurRadius: 8,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton.icon(
                            onPressed: onApprove,
                            icon: Icon(Icons.check_rounded, color: Colors.white, size: 18.sp),
                            label: Text(
                              'Konfirmasi',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                fontSize: 14.sp,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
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
    );
  }

  String _formatPeriod(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 
                    'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${months[date.month - 1]} ${date.year}';
  }
}
