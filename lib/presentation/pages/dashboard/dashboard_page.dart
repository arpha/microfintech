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
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_input_dialog.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_detail_dialog.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:microfintech/services/emergency_alarm_service.dart';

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

  bool _showLoadingActions = false;
  String _debugStatus = 'Memualai...';

  @override
  void initState() {
    super.initState();
    _loadTenantInfo();
    // Stop alarm if it's playing (e.g. app opened from notification)
    EmergencyAlarmService().stopAlarm();
    
    // Safety: Show actions if loading takes too long
    Future.delayed(const Duration(seconds: 5), () {
      if (mounted && _tenantId == null) {
        setState(() => _showLoadingActions = true);
      }
    });
  }

  List<Map<String, dynamic>> _userTenants = []; // Store available tenants

  Future<void> _loadTenantInfo() async {
    try {
      final uid = FirebaseAuth.instance.currentUser?.uid;
      setState(() => _debugStatus = 'Mendapatkan ID User...');
      print('DEBUG: Loading tenant info for user: $uid');
      
      if (uid != null) {
        setState(() => _debugStatus = 'Mencari data paguyuban...');
        
        // Safety: If loading takes too long (e.g. 5 seconds), force redirect to selection
        // This handles cases where firestore might hang or return empty silently
        Future.delayed(const Duration(seconds: 5), () {
          if (mounted && _tenantId == null) {
            print('DEBUG: Loading timeout - forcing redirect');
            context.go('/tenant-selection');
          }
        });

        // 1. Get all tenants for this user
        final tenants = await _firestoreService.getUserTenants(uid);
        print('DEBUG: Found ${tenants.length} tenants');
        
        if (mounted) {
          setState(() => _debugStatus = 'Ditemukan ${tenants.length} paguyuban. Memuat detail...');
        }
        
        if (tenants.isNotEmpty) {
          String? selectedTenantId;
          
          // 2. Check SharedPrefs for previously selected tenant
          final prefs = await SharedPreferences.getInstance();
          final storedTenantId = prefs.getString('selected_tenant_id');
          
          // Validate if stored ID still exists in user's tenants
          if (storedTenantId != null && tenants.any((t) => t['tenantId'] == storedTenantId)) {
            selectedTenantId = storedTenantId;
          } else {
            selectedTenantId = tenants.first['tenantId'];
          }

          setState(() => _debugStatus = 'Menyiapkan tampilan dashboard...');
          final tenant = await _firestoreService.getTenant(selectedTenantId!);
          final user = await _firestoreService.getCurrentUser(selectedTenantId, uid);
          
          if (mounted) {
            setState(() {
              _userTenants = tenants;
              _tenantId = selectedTenantId;
              _tenantName = tenant?.name ?? 'Paguyuban';
              _currentUser = user;
              _roleService = RoleService(user);
            });
          }
        } else {
          // No tenants found for this user (e.g. new registration)
          setState(() => _debugStatus = 'Tidak ada paguyuban. Mengalihkan...');
          print('DEBUG: No tenants found - redirecting');
          if (mounted) {
            context.go('/tenant-selection');
          }
        }
      } else {
        setState(() => _debugStatus = 'User ID tidak ditemukan (belum login)');
      }
    } catch (e) {
      print('Error loading tenant info: $e');
      if (mounted) {
        setState(() {
          _debugStatus = 'Error: $e';
          _showLoadingActions = true;
        });
      }
    }
  }

  Future<void> _switchTenant(String newTenantId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('selected_tenant_id', newTenantId);
    
    // Reload dashboard
    setState(() {
       _tenantId = null; // Trigger loading state
    });
    _loadTenantInfo();
  }

  void _showTenantSwitcherDialog() {
    showDialog(
      context: context,
      builder: (context) => SimpleDialog(
        title: const Text('Pilih Paguyuban'),
        children: _userTenants.map((tenant) {
          final isSelected = tenant['tenantId'] == _tenantId;
          return SimpleDialogOption(
            onPressed: () {
              Navigator.pop(context);
              if (!isSelected) {
                _switchTenant(tenant['tenantId']);
              }
            },
            child: Row(
              children: [
                Icon(
                  isSelected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                  color: isSelected ? AppTheme.primaryColor : Colors.grey,
                ),
                SizedBox(width: 12.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tenant['tenantName'],
                      style: TextStyle(
                        fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                        fontSize: 16.sp,
                      ),
                    ),
                    Text(
                      (tenant['role'] as String).toUpperCase(),
                      style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
          );
        }).toList(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const CircularProgressIndicator(),
              SizedBox(height: 16.h),
              Text(
                _debugStatus,
                style: TextStyle(color: Colors.grey, fontSize: 14.sp),
              ),
              if (_showLoadingActions) ...[
                SizedBox(height: 24.h),
                Text('Memuat data lama...', style: TextStyle(color: Colors.grey, fontSize: 14.sp)),
                SizedBox(height: 16.h),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                     ElevatedButton(
                      onPressed: () {
                         setState(() {
                           _showLoadingActions = false;
                           // Trigger forced reload
                           _loadTenantInfo(); 
                         });
                      },
                      child: const Text('Coba Lagi'),
                    ),
                    SizedBox(width: 12.w),
                    OutlinedButton(
                      onPressed: () async {
                        await FirebaseAuth.instance.signOut();
                        if (mounted) context.go('/login');
                      },
                      child: const Text('Keluar (Logout)'),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      );
    }

    final isAdmin = _roleService?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: _userTenants.length > 1 ? _showTenantSwitcherDialog : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Flexible(
                child: Text(
                  _tenantName ?? 'Dashboard',
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (_userTenants.length > 1) ...[
                SizedBox(width: 8.w),
                Icon(Icons.arrow_drop_down_circle_outlined, size: 20.sp),
              ],
            ],
          ),
        ),
        actions: [
          if (isAdmin) ...[
            StreamBuilder<List<ContributionModel>>(
              stream: _firestoreService.getPendingPaymentsStream(_tenantId!),
              builder: (context, snapshot) {
                final count = snapshot.data?.length ?? 0;
                return Badge(
                  isLabelVisible: count > 0,
                  label: Text('$count'),
                  child: IconButton(
                    icon: const Icon(Icons.payments),
                    onPressed: () => context.push('/pending-payments'),
                    tooltip: 'Verifikasi Pembayaran',
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.person_add),
              onPressed: () => context.push('/pending-users'),
              tooltip: 'Persetujuan Member',
            ),
            IconButton(
              icon: const Icon(Icons.settings),
              onPressed: () => context.push('/tenant-settings'),
              tooltip: 'Pengaturan',
            ),
          ],
          IconButton(
            icon: const Icon(Icons.warning_rounded, color: Colors.red),
            onPressed: () => context.push('/emergency-alert'),
            tooltip: 'Tombol Darurat',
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
              
              // Native Ad
              const NativeAdWidget(),
              SizedBox(height: 16.h),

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
                } else if (tx.type == TransactionType.deposit) {
                  totalBalance += tx.amount;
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
              // Only show expense/income buttons for admin
              if (_roleService?.isAdmin ?? false)
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _showTransactionDialog(TransactionType.expense),
                        icon: const Icon(Icons.outbox, color: Colors.white, size: 20),
                        label: Text('Pengeluaran', style: TextStyle(fontSize: 12.sp)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red.shade400,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                        ),
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _showTransactionDialog(TransactionType.deposit),
                        icon: const Icon(Icons.savings, color: Colors.white, size: 20),
                        label: Text('Pemasukan', style: TextStyle(fontSize: 12.sp)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.successColor,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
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
      },
    );
  }

  Widget _buildStatsRow() {
    final isAdmin = _roleService?.isAdmin ?? false;
    final linkedMemberId = _roleService?.linkedMemberId;
    
    return StreamBuilder<List<MemberModel>>(
      stream: _firestoreService.getMembersStream(_tenantId!),
      builder: (context, memberSnapshot) {
        return StreamBuilder<List<ContributionModel>>(
          stream: _firestoreService.getContributionsStream(_tenantId!),
          builder: (context, contribSnapshot) {
            int memberCount = 0;
            int paidCount = 0;
            int pendingCount = 0;
            double totalOwed = 0;

            if (memberSnapshot.hasData) {
              memberCount = memberSnapshot.data!.where((m) => m.isActive).length;
            }
            if (contribSnapshot.hasData) {
              final contributions = contribSnapshot.data!;
              
              if (isAdmin) {
                // Admin sees global stats
                paidCount = contributions.where((c) => c.status == ContributionStatus.paid).length;
                pendingCount = contributions.where((c) => c.status != ContributionStatus.paid).length;
              } else if (linkedMemberId != null) {
                // Member sees personal stats
                final myContributions = contributions.where((c) => c.memberId == linkedMemberId).toList();
                paidCount = myContributions.where((c) => c.status == ContributionStatus.paid).length;
                pendingCount = myContributions.where((c) => c.status != ContributionStatus.paid).length;
                totalOwed = myContributions
                    .where((c) => c.status != ContributionStatus.paid)
                    .fold(0.0, (sum, c) => sum + c.totalAmount);
              }
            }

            if (isAdmin) {
              // Admin view - show global stats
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
            } else {
              // Member view - show personal stats
              return Row(
                children: [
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
                      iconColor: pendingCount > 0 ? AppTheme.warningColor : AppTheme.successColor,
                      label: 'Belum Bayar',
                      value: '$pendingCount',
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: _StatCard(
                      icon: Icons.account_balance_wallet,
                      iconColor: totalOwed > 0 ? Colors.red : AppTheme.successColor,
                      label: 'Total Utang',
                      value: currencyFormat.format(totalOwed),
                      isSmallText: true,
                    ),
                  ),
                ],
              );
            }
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
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => TransactionDetailDialog(transaction: {
                  'type': 'contribution',
                  'amount': c.totalAmount,
                  'date': c.paidAt ?? c.periodDate,
                  'name': c.memberName,
                  'description': _formatPeriod(c.periodDate),
                  'proofUrl': c.paymentProofUrl,
                  'details': 'Status: ${c.status == ContributionStatus.paid ? "Lunas" : "Pending"}',
                }),
              );
            },
          )).toList(),
        );
      },
    );
  }

  String _formatPeriod(DateTime date) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return 'Iuran ${months[date.month - 1]} ${date.year}';
  }

  void _showTransactionDialog(TransactionType type) {
    if (_tenantId != null && _currentUser != null) {
      showDialog(
        context: context,
        builder: (context) => TransactionInputDialog(
          tenantId: _tenantId!,
          userId: _currentUser!.id,
          initialType: type,
        ),
      );
    }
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
  final bool isSmallText;

  const _StatCard({required this.icon, required this.iconColor, required this.label, required this.value, this.isSmallText = false});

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
            Text(value, style: TextStyle(fontSize: isSmallText ? 12.sp : 20.sp, fontWeight: FontWeight.bold)),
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
  final VoidCallback? onTap;

  const _TransactionItem({
    required this.name, 
    required this.type, 
    required this.amount, 
    required this.isCredit,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        onTap: onTap,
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
