import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:intl/intl.dart';
import 'package:collection/collection.dart';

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
      final tenantId = await _firestoreService.getUserTenantId(uid);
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
    return Scaffold(
      appBar: AppBar(
        title: const Text('Verifikasi Pembayaran'),
      ),
      body: _tenantId == null
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<List<ContributionModel>>(
              stream: _firestoreService.getPendingPaymentsStream(_tenantId!),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final payments = snapshot.data ?? [];

                if (payments.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.check_circle_outline,
                          size: 80.sp,
                          color: AppTheme.successColor.withValues(alpha: 0.5),
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'Tidak ada pembayaran pending',
                          style: TextStyle(fontSize: 16.sp, color: Colors.grey),
                        ),
                      ],
                    ),
                  );
                }

                // Group payments logic
                final groupedPayments = _groupPayments(payments);

                return ListView.builder(
                  padding: EdgeInsets.all(16.w),
                  itemCount: groupedPayments.length,
                  itemBuilder: (context, index) {
                    final group = groupedPayments[index];
                    return _PaymentGroupCard(
                      group: group,
                      currencyFormat: currencyFormat,
                      onApprove: () => _showApproveDialog(group),
                      onReject: () => _showRejectDialog(group),
                      onViewProof: () => _showProofDialog(group),
                    );
                  },
                );
              },
            ),
    );
  }

  List<_PaymentGroup> _groupPayments(List<ContributionModel> payments) {
    final groups = <_PaymentGroup>[];
    final processedIds = <String>{};

    // 1. Group by Unique Code > 0
    final byUniqueCode = groupBy(
      payments.where((p) => p.uniqueCode > 0), 
      (p) => p.uniqueCode
    );

    byUniqueCode.forEach((code, items) {
       if (items.isNotEmpty) {
         groups.add(_PaymentGroup(
           items: items,
           uniqueCode: code,
           paymentProofUrl: items.first.paymentProofUrl,
           memberName: items.first.memberName,
           submittedAt: items.first.submittedAt,
         ));
         processedIds.addAll(items.map((i) => i.id));
       }
    });

    // 2. Group by paymentProofUrl for remaining items
    final remaining = payments.where((p) => !processedIds.contains(p.id));
    
    final byProof = groupBy(
      remaining.where((p) => p.paymentProofUrl != null),
      (p) => p.paymentProofUrl
    );

     byProof.forEach((url, items) {
       if (items.isNotEmpty) {
         groups.add(_PaymentGroup(
           items: items,
           uniqueCode: 0,
           paymentProofUrl: url,
           memberName: items.first.memberName,
           submittedAt: items.first.submittedAt,
         ));
         processedIds.addAll(items.map((i) => i.id));
       }
    });

    // 3. Leftovers (no code, no proof)
    final leftovers = payments.where((p) => !processedIds.contains(p.id));
    for (final item in leftovers) {
       groups.add(_PaymentGroup(
           items: [item],
           uniqueCode: 0,
           paymentProofUrl: item.paymentProofUrl,
           memberName: item.memberName,
           submittedAt: item.submittedAt,
         ));
    }

    // Sort by submittedAt desc
    groups.sort((a, b) => (b.submittedAt ?? DateTime.now()).compareTo(a.submittedAt ?? DateTime.now()));

    return groups;
  }

  void _showProofDialog(_PaymentGroup group) {
    if (group.paymentProofUrl == null) {
       ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Tidak ada bukti transfer')));
       return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('Bukti Transfer'),
          ),
          body: Center(
                  child: InteractiveViewer(
                    child: CachedNetworkImage(
                      imageUrl: group.paymentProofUrl!,
                      placeholder: (context, url) => const Center(
                        child: CircularProgressIndicator(),
                      ),
                      errorWidget: (context, url, error) => const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.error, size: 48),
                            SizedBox(height: 16),
                            Text('Gagal memuat gambar'),
                          ],
                        ),
                      ),
                      fit: BoxFit.contain,
                    ),
                  ),
                ),
        ),
      ),
    );
  }

  void _showApproveDialog(_PaymentGroup group) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Approve'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Yakin approve pembayaran dari:'),
            SizedBox(height: 8.h),
            Text(
              group.memberName,
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 8.h),
            Text('${group.items.length} Periode:'),
            ...group.items.take(3).map((i) => Text('- ${_formatPeriod(i.periodDate)}')),
            if (group.items.length > 3) Text('+${group.items.length - 3} lainnya...'),
            SizedBox(height: 8.h),
            Text('Total Nominal: ${currencyFormat.format(group.totalAmount + group.uniqueCode)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(context);
              await _approveBulk(group);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.successColor,
            ),
            child: const Text('Approve Semua', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showRejectDialog(_PaymentGroup group) {
    final reasonController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tolak Pembayaran'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pembayaran dari: ${group.memberName}'),
             SizedBox(height: 8.h),
            Text('${group.items.length} Item akan ditolak.'),
            SizedBox(height: 16.h),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: 'Alasan Penolakan',
                hintText: 'Contoh: Bukti transfer tidak jelas',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          ElevatedButton(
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
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Tolak Semua', style: TextStyle(color: Colors.white)),
          ),
        ],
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

  String _formatPeriod(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 
                    'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${months[date.month - 1]} ${date.year}';
  }
}

class _PaymentGroup {
  final List<ContributionModel> items;
  final int uniqueCode;
  final String? paymentProofUrl;
  final String memberName;
  final DateTime? submittedAt;

  _PaymentGroup({
    required this.items, 
    required this.uniqueCode, 
    this.paymentProofUrl, 
    required this.memberName,
    this.submittedAt,
  });

  double get totalAmount => items.fold(0, (sum, i) => sum + i.totalAmount);
}

class _PaymentGroupCard extends StatelessWidget {
  final _PaymentGroup group;
  final NumberFormat currencyFormat;
  final VoidCallback onApprove;
  final VoidCallback onReject;
  final VoidCallback onViewProof;

  const _PaymentGroupCard({
    required this.group,
    required this.currencyFormat,
    required this.onApprove,
    required this.onReject,
    required this.onViewProof,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
             Row(
              children: [
                CircleAvatar(
                  radius: 20.r,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                  child: Text(
                    group.memberName.isNotEmpty
                        ? group.memberName[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: AppTheme.primaryColor,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        group.memberName,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '${group.items.length} Periode',
                        style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    'Pending',
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                      color: Colors.orange,
                    ),
                  ),
                ),
              ],
            ),
            
            SizedBox(height: 12.h),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: group.items.take(2).map((item) => Padding(
                padding: EdgeInsets.symmetric(vertical: 2.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(_formatPeriod(item.periodDate), style: const TextStyle(color: Colors.grey)),
                    Text(currencyFormat.format(item.totalAmount)),
                  ],
                ),
              )).toList(),
            ),
             if (group.items.length > 2)
              Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Text('+ ${group.items.length - 2} periode lainnya...', style: TextStyle(fontSize: 11.sp, color: Colors.grey)),
              ),
            
            SizedBox(height: 12.h),
            Divider(),
             SizedBox(height: 8.h),
             
              Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total: ${currencyFormat.format(group.totalAmount + group.uniqueCode)}',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                    if (group.uniqueCode > 0)
                      Text(
                        '(Termasuk kode +${group.uniqueCode})',
                        style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                      ),
                  ],
                ),
                TextButton.icon(
                  onPressed: onViewProof,
                  icon: const Icon(Icons.image),
                  label: const Text('Bukti'),
                ),
              ],
            ),
             SizedBox(height: 12.h),

             Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: const BorderSide(color: Colors.red),
                    ),
                    child: const Text('Tolak'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onApprove,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.successColor,
                    ),
                    child: const Text('Approve', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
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
