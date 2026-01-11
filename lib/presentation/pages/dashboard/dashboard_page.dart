import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:intl/intl.dart';

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;
  String? _tenantName;
  UserModel? _currentUser;
  RoleService? _roleService;

  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  @override
  void initState() {
    super.initState();
    _loadTenantInfo();
  }

  Future<void> _loadTenantInfo() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final tenantId = await _firestoreService.getUserTenantId(uid);
      if (tenantId != null) {
        final tenant = await _firestoreService.getTenant(tenantId);
        final user = await _firestoreService.getCurrentUser(tenantId, uid);
        if (mounted) {
          setState(() {
            _tenantId = tenantId;
            _tenantName = tenant?.name ?? 'Paguyuban';
            _currentUser = user;
            _roleService = RoleService(user);
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isAdmin = _roleService?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(_tenantName ?? 'Dashboard'),
        actions: [
          if (isAdmin)
            IconButton(
              icon: const Icon(Icons.person_add),
              onPressed: () => context.push('/pending-users'),
              tooltip: 'Persetujuan Member',
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => setState(() {}),
          ),
          IconButton(
            icon: const Icon(Icons.account_circle),
            onPressed: () => context.push('/profile'),
            tooltip: 'Profil Saya',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => setState(() {}),
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Balance Card with Real Data
              _buildBalanceCard(),
              SizedBox(height: 24.h),

              // Quick Stats from Firestore
              Text(
                'Ringkasan',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 12.h),
              _buildStatsRow(),
              SizedBox(height: 24.h),

              // Active Arisan
              Text(
                'Arisan Aktif',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600),
              ),
              SizedBox(height: 12.h),
              _buildArisanCard(),
              SizedBox(height: 24.h),

              // Recent Contributions
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Iuran Terbaru',
                    style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              _buildRecentContributions(),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildBalanceCard() {
    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!),
      builder: (context, contribSnapshot) {
        return StreamBuilder<List<TransactionModel>>(
          stream: _firestoreService.getTransactionsStream(_tenantId!, limit: 500),
          builder: (context, txSnapshot) {
            double totalBalance = 0;
            
            // Add Income from Contributions
            if (contribSnapshot.hasData) {
              print('DEBUG: Found ${contribSnapshot.data!.length} contributions');
              for (var c in contribSnapshot.data!) {
                print('DEBUG: Contrib ${c.memberName} status=${c.status} amount=${c.totalAmount}');
                if (c.status == ContributionStatus.paid) {
                  totalBalance += c.totalAmount;
                }
              }
            }

            // Subtract Expenses from Transactions
            if (txSnapshot.hasData) {
              print('DEBUG: Found ${txSnapshot.data!.length} transactions');
              for (var tx in txSnapshot.data!) {
                 print('DEBUG: Tx type=${tx.type} amount=${tx.amount}');
                if (tx.type == TransactionType.expense) {
                  totalBalance -= tx.amount;
                }
              }
            }
            
            print('DEBUG: Final Total Balance = $totalBalance');

            final now = DateTime.now();
        final months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
          'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];

        return Container(
          width: double.infinity,
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(20.r),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryColor.withValues(alpha: 0.3),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  GestureDetector(
                    onTap: () {
                      if (_roleService?.isAdmin ?? false) {
                        showDialog(
                          context: context,
                          builder: (context) => AlertDialog(
                            title: const Text('Debug Info'),
                            content: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text('Tenant: $_tenantId'),
                                Text('Contribs: ${contribSnapshot.data?.length ?? 0}'),
                                Text('Tx: ${txSnapshot.data?.length ?? 0}'),
                                Text('Paid Contribs: ${contribSnapshot.data?.where((c) => c.status == ContributionStatus.paid).length ?? 0}'),
                                Text('Expenses: ${txSnapshot.data?.where((t) => t.type == TransactionType.expense).length ?? 0}'),
                                Text('Raw Calc: $totalBalance'),
                              ],
                            ),
                            actions: [TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK'))],
                          ),
                        );
                      }
                    },
                    child: Text(
                      'Saldo Kas',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.9),
                        fontSize: 14.sp,
                      ),
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Text(
                      '${months[now.month - 1]} ${now.year}',
                      style: TextStyle(color: Colors.white, fontSize: 12.sp),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              contribSnapshot.connectionState == ConnectionState.waiting || 
              txSnapshot.connectionState == ConnectionState.waiting
                  ? const CircularProgressIndicator(color: Colors.white)
                  : Text(
                      currencyFormat.format(totalBalance),
                       style: TextStyle(
                        color: Colors.white,
                        fontSize: 32.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
              SizedBox(height: 20.h),
              
              // Only show expense button for admin
              if (_roleService?.isAdmin ?? false)
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => _showAddExpenseDialog(),
                    icon: const Icon(Icons.outbox, color: AppTheme.primaryColor),
                    label: const Text('Catat Pengeluaran', 
                      style: TextStyle(color: AppTheme.primaryColor, fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.primaryColor,
                    ),
                  ),
                ),
            ],
          ),
        );
      },
        );
      },
    );
  }

  Widget _buildStatsRow() {
    return StreamBuilder<List<MemberModel>>(
      stream: _firestoreService.getMembersStream(_tenantId!),
      builder: (context, memberSnapshot) {
        return StreamBuilder<List<ContributionModel>>(
          stream: _firestoreService.getContributionsStream(_tenantId!),
          builder: (context, contribSnapshot) {
            int memberCount = 0;
            int paidCount = 0;
            int pendingCount = 0;

            if (memberSnapshot.hasData) {
              memberCount = memberSnapshot.data!.where((m) => m.isActive).length;
            }
            if (contribSnapshot.hasData) {
              paidCount = contribSnapshot.data!.where((c) => c.status == ContributionStatus.paid).length;
              pendingCount = contribSnapshot.data!.where((c) => c.status != ContributionStatus.paid).length;
            }

            return Row(
              children: [
                Expanded(
                  child: _StatCard(
                    icon: Icons.people_rounded,
                    iconColor: AppTheme.primaryColor,
                    label: 'Anggota',
                    value: '$memberCount',
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: _StatCard(
                    icon: Icons.check_circle_rounded,
                    iconColor: AppTheme.successColor,
                    label: 'Lunas',
                    value: '$paidCount',
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: _StatCard(
                    icon: Icons.warning_rounded,
                    iconColor: AppTheme.warningColor,
                    label: 'Tunggakan',
                    value: '$pendingCount',
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildArisanCard() {
    return StreamBuilder<List<ArisanModel>>(
      stream: _firestoreService.getArisanStream(_tenantId!),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return Card(child: Padding(
            padding: EdgeInsets.all(16.w),
            child: const Center(child: CircularProgressIndicator()),
          ));
        }

        final activeArisan = snapshot.data?.where((a) => a.status == ArisanStatus.active).toList() ?? [];

        if (activeArisan.isEmpty) {
          return Card(
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Center(
                child: Text(
                  'Belum ada arisan aktif',
                  style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                ),
              ),
            ),
          );
        }

        final arisan = activeArisan.first;
        return Card(
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          arisan.name,
                          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          'Putaran ke-${arisan.currentRound} dari ${arisan.totalMembers}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Theme.of(context).textTheme.bodySmall?.color,
                          ),
                        ),
                      ],
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: AppTheme.successColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        'Aktif',
                        style: TextStyle(
                          color: AppTheme.successColor,
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                LinearProgressIndicator(
                  value: arisan.rounds.length / arisan.totalMembers,
                  backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                  valueColor: const AlwaysStoppedAnimation<Color>(AppTheme.primaryColor),
                  borderRadius: BorderRadius.circular(10.r),
                  minHeight: 8.h,
                ),
                SizedBox(height: 12.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Pot: ${currencyFormat.format(arisan.totalPot)}',
                      style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
                    ),
                    Text(
                      '${arisan.totalMembers} peserta',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRecentContributions() {
    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!, status: ContributionStatus.paid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final contributions = (snapshot.data ?? []).take(5).toList();

        if (contributions.isEmpty) {
          return Card(
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Center(
                child: Text(
                  'Belum ada pembayaran',
                  style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                ),
              ),
            ),
          );
        }

        return Column(
          children: contributions.map((c) => _TransactionItem(
            name: c.memberName,
            type: _formatPeriod(c.periodDate),
            amount: currencyFormat.format(c.totalAmount),
            isCredit: true,
          )).toList(),
        );
      },
    );
  }

  String _formatPeriod(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return 'Iuran ${months[date.month - 1]} ${date.year}';
  }

  void _showAddExpenseDialog() {
    final amountController = TextEditingController();
    final descriptionController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          return AlertDialog(
            title: const Text('Catat Pengeluaran'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountController,
                  decoration: const InputDecoration(
                    labelText: 'Jumlah',
                    prefixText: 'Rp ',
                  ),
                  keyboardType: TextInputType.number,
                ),
                SizedBox(height: 16.h),
                TextField(
                  controller: descriptionController,
                  decoration: const InputDecoration(
                    labelText: 'Keterangan',
                    hintText: 'Contoh: Beli alat tulis, konsumsi rapat',
                  ),
                  maxLines: 3,
                ),
              ],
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
                        if (amountController.text.isEmpty || descriptionController.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Semua field harus diisi')),
                          );
                          return;
                        }

                        setDialogState(() => isLoading = true);

                        try {
                          final amount = double.parse(amountController.text.replaceAll(RegExp(r'[^0-9]'), ''));
                          
                          final transaction = TransactionModel(
                            id: '',
                            tenantId: _tenantId!,
                            type: TransactionType.expense,
                            amount: amount,
                            description: descriptionController.text,
                            createdAt: DateTime.now(),
                            createdBy: _roleService?.currentUser?.id ?? '',
                          );

                          await _firestoreService.createTransaction(_tenantId!, transaction);

                          if (mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Pengeluaran berhasil dicatat')),
                            );
                          }
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Error: $e')),
                          );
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

  void _handleLogout() async {
    await FirebaseAuth.instance.signOut();
  }
}

class _BalanceInfo extends StatelessWidget {
  final IconData icon;
  final String label;
  final String amount;
  final Color color;

  const _BalanceInfo({required this.icon, required this.label, required this.amount, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(color: color.withValues(alpha: 0.2), shape: BoxShape.circle),
            child: Icon(icon, color: Colors.white, size: 16.sp),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 11.sp)),
                Text(amount, style: TextStyle(color: Colors.white, fontSize: 13.sp, fontWeight: FontWeight.w600)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  const _StatCard({required this.icon, required this.iconColor, required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(color: iconColor.withValues(alpha: 0.1), shape: BoxShape.circle),
              child: Icon(icon, color: iconColor, size: 20.sp),
            ),
            SizedBox(height: 8.h),
            Text(value, style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold)),
            Text(label, style: TextStyle(fontSize: 12.sp, color: Theme.of(context).textTheme.bodySmall?.color)),
          ],
        ),
      ),
    );
  }
}

class _TransactionItem extends StatelessWidget {
  final String name;
  final String type;
  final String amount;
  final bool isCredit;

  const _TransactionItem({required this.name, required this.type, required this.amount, required this.isCredit});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: isCredit
              ? AppTheme.successColor.withValues(alpha: 0.1)
              : AppTheme.warningColor.withValues(alpha: 0.1),
          child: Icon(
            isCredit ? Icons.arrow_downward : Icons.arrow_upward,
            color: isCredit ? AppTheme.successColor : AppTheme.warningColor,
          ),
        ),
        title: Text(name, style: TextStyle(fontWeight: FontWeight.w500, fontSize: 14.sp)),
        subtitle: Text(type, style: TextStyle(fontSize: 12.sp)),
        trailing: Text(
          '+$amount',
          style: TextStyle(
            color: AppTheme.successColor,
            fontWeight: FontWeight.w600,
            fontSize: 14.sp,
          ),
        ),
      ),
    );
  }
}
