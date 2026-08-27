import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/pdf_report_service.dart';
import 'package:microfintech/services/excel_report_service.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_input_dialog.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_detail_dialog.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/services/tenant_service.dart';

class TransactionListPage extends StatefulWidget {
  const TransactionListPage({super.key});

  @override
  State<TransactionListPage> createState() => _TransactionListPageState();
}

class _TransactionListPageState extends State<TransactionListPage> {
  final _firestoreService = FirestoreService();
  final _pdfService = PdfReportService();
  final _excelService = ExcelReportService();
  String? _tenantId;
  String? _tenantName;
  UserModel? _currentUser;
  String _selectedFilter = 'all';
  
  // Month/Year filter
  int _selectedMonth = DateTime.now().month;
  int _selectedYear = DateTime.now().year;

  // Date formatters
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );
  final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

  @override
  void initState() {
    super.initState();
    _loadTenantId().then((_) => _checkLostCameraData());
  }

  Future<void> _checkLostCameraData() async {
    final ImagePicker picker = ImagePicker();
    final LostDataResponse response = await picker.retrieveLostData();
    
    if (response.isEmpty) return;
    
    if (response.file != null) {
      // Reopen the dialog with the recovered file
      if (_tenantId != null && _currentUser != null && mounted) {
        showDialog(
          context: context,
          builder: (context) => TransactionInputDialog(
            tenantId: _tenantId!,
            userId: _currentUser!.id,
            recoveryFile: response.file,
          ),
        );
      }
    }
  }

  Future<void> _loadTenantId() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final prefs = await SharedPreferences.getInstance();
      String? tenantId = prefs.getString('selected_tenant_id');
      
      tenantId ??= await _firestoreService.getUserTenantId(uid);
      
      if (tenantId != null) {
        final tenant = await _firestoreService.getTenant(tenantId);
        if (mounted) {
          setState(() {
            _tenantId = tenantId;
            _tenantName = tenant?.name ?? 'Grup';
          });
          
          final user = await _firestoreService.getCurrentUser(tenantId, uid);
          if (mounted) setState(() => _currentUser = user);
        }
      }
    }
  }

  Future<void> _exportPdf() async {
    if (_tenantId == null) return;
    
    // PDF reports are now free for all users
    /*
    if (!TenantService.instance.isPremiumActive) {
      _showPremiumGroupDialog();
      return;
    }
    */
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Menyiapkan laporan keuangan...')),
    );
    
    final contributions = await _firestoreService.getContributionsStream(_tenantId!).first;
    final transactions = await _firestoreService.getTransactionsStream(_tenantId!, limit: 1000).first;
    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final users = await _firestoreService.getUsersStream(_tenantId!).first;

    final voluntaryMemberIds = <String>{};
    final userMap = {for (var u in users) u.id: u};
    for (var m in members) {
      if (m.linkedUserId != null) {
        final u = userMap[m.linkedUserId];
        if (u != null && u.contributionType == UserContributionType.voluntary) {
          voluntaryMemberIds.add(m.id);
        }
      }
    }

    final filteredContributions = contributions.where((c) {
      if (c.status == ContributionStatus.paid) return true;
      return !voluntaryMemberIds.contains(c.memberId);
    }).toList();
    
    final periodStart = DateTime(_selectedYear, _selectedMonth, 1);
    final periodEnd = DateTime(_selectedYear, _selectedMonth + 1, 0);
    
    await _pdfService.generateFinancialReport(
      tenantName: _tenantName ?? 'Grup',
      contributions: filteredContributions,
      transactions: transactions,
      periodStart: periodStart,
      periodEnd: periodEnd,
    );
  }
  
  Future<void> _exportExcel() async {
    if (_tenantId == null) return;
    
    // Excel reports are now free for all users
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Menyiapkan file Excel...')),
    );
    
    final contributions = await _firestoreService.getContributionsStream(_tenantId!).first;
    final transactions = await _firestoreService.getTransactionsStream(_tenantId!, limit: 1000).first;
    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final users = await _firestoreService.getUsersStream(_tenantId!).first;

    final voluntaryMemberIds = <String>{};
    final userMap = {for (var u in users) u.id: u};
    for (var m in members) {
      if (m.linkedUserId != null) {
        final u = userMap[m.linkedUserId];
        if (u != null && u.contributionType == UserContributionType.voluntary) {
          voluntaryMemberIds.add(m.id);
        }
      }
    }

    final filteredContributions = contributions.where((c) {
      if (c.status == ContributionStatus.paid) return true;
      return !voluntaryMemberIds.contains(c.memberId);
    }).toList();
    
    final periodStart = DateTime(_selectedYear, _selectedMonth, 1);
    final periodEnd = DateTime(_selectedYear, _selectedMonth + 1, 0);
    
    await _excelService.generateFinancialReport(
      tenantName: _tenantName ?? 'Grup',
      contributions: filteredContributions,
      transactions: transactions,
      periodStart: periodStart,
      periodEnd: periodEnd,
    );
  }

  String _getMonthName(int month) {
    const months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
    return months[month - 1];
  }

  void _showPremiumGroupDialog() {
    showDialog(
      context: context,
      builder: (context) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Container(
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(32.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Header with Gradient
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(vertical: 32.h),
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
                        child: Icon(Icons.stars_rounded, color: Colors.white, size: 40.sp),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Fitur Premium PRO',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Buka kunci akses laporan profesional',
                        style: TextStyle(
                          color: Colors.white.withOpacity(0.9),
                          fontSize: 13.sp,
                        ),
                      ),
                    ],
                  ),
                ),

                Padding(
                  padding: EdgeInsets.all(24.w),
                  child: Column(
                    children: [
                      Text(
                        'Laporan Excel adalah fitur Premium Grup. Dengan mengaktifkan PRO, seluruh anggota akan terbebas dari iklan dan Admin dapat mengakses fitur laporan detail profesional.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: isDark ? Colors.white70 : Colors.black54,
                          height: 1.5,
                        ),
                      ),
                      SizedBox(height: 32.h),
                      
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context); // Close dialog
                            context.push('/tenant-settings?action=upgrade');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.amber.shade700,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 16.h),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                            elevation: 0,
                          ),
                          child: const Text('Pelajari Lebih Lanjut', style: TextStyle(fontWeight: FontWeight.bold)),
                        ),
                      ),
                      
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: Text(
                          'Nanti Saja',
                          style: TextStyle(color: Colors.grey, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8.h),
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final tenantId = _tenantId;
    if (tenantId == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(tenantId, status: ContributionStatus.paid),
      builder: (context, contribSnapshot) {
        return StreamBuilder<List<ArisanModel>>(
          stream: _firestoreService.getArisanStream(tenantId),
          builder: (context, arisanSnapshot) {
            return StreamBuilder<List<TransactionModel>>(
              stream: _firestoreService.getTransactionsStream(tenantId, limit: 200),
              builder: (context, txSnapshot) {
                if (contribSnapshot.connectionState == ConnectionState.waiting ||
                    arisanSnapshot.connectionState == ConnectionState.waiting ||
                    txSnapshot.connectionState == ConnectionState.waiting) {
                  return const Scaffold(body: Center(child: CircularProgressIndicator()));
                }

                if (contribSnapshot.hasError || arisanSnapshot.hasError || txSnapshot.hasError) {
                  return Scaffold(
                    body: Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(Icons.error_outline_rounded, color: Colors.red, size: 48),
                          SizedBox(height: 16.h),
                          const Text('Gagal memuat data transaksi'),
                          TextButton(onPressed: () => _loadTenantId(), child: const Text('Coba Lagi')),
                        ],
                      ),
                    ),
                  );
                }

                final contributions = contribSnapshot.data ?? [];
                final arisanList = arisanSnapshot.data ?? [];
                final transactions = txSnapshot.data ?? [];

                return Scaffold(
                  body: CustomScrollView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    slivers: [
                      // Dynamic Premium Header
                      SliverAppBar(
                        expandedHeight: 220.h,
                        pinned: true,
                        stretch: true,
                        backgroundColor: AppTheme.primaryColor,
                        elevation: 0,
                        leading: IconButton(
                          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                          onPressed: () => context.pop(),
                        ),
                        actions: [
                          if (RoleService(_currentUser).canViewAllTransactions)
                            IconButton(
                              icon: const Icon(Icons.description_rounded, color: Colors.white),
                              tooltip: 'Export Laporan',
                              onPressed: () => _showExportOptions(),
                            ),
                        ],
                        flexibleSpace: FlexibleSpaceBar(
                          stretchModes: const [StretchMode.zoomBackground, StretchMode.blurBackground],
                          background: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [AppTheme.primaryColor, AppTheme.primaryColor.withOpacity(0.8), Colors.blue.shade900],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                            ),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: -50.w,
                                  top: -50.h,
                                  child: Icon(Icons.receipt_long_rounded, size: 200.sp, color: Colors.white.withOpacity(0.05)),
                                ),
                                Padding(
                                  padding: EdgeInsets.fromLTRB(24.w, 100.h, 24.w, 20.h),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Riwayat Transaksi',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 24.sp,
                                          fontWeight: FontWeight.bold,
                                          letterSpacing: -0.5,
                                        ),
                                      ),
                                      SizedBox(height: 12.h),
                                      GestureDetector(
                                        onTap: () => _showMonthYearPicker(),
                                        child: Container(
                                          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                                          decoration: BoxDecoration(
                                            color: Colors.white.withOpacity(0.15),
                                            borderRadius: BorderRadius.circular(12.r),
                                            border: Border.all(color: Colors.white24),
                                          ),
                                          child: Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Icon(Icons.calendar_month_rounded, color: Colors.white, size: 18.sp),
                                              SizedBox(width: 10.w),
                                              Text(
                                                '${_getMonthName(_selectedMonth)} $_selectedYear',
                                                style: TextStyle(
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w600,
                                                  fontSize: 14.sp,
                                                ),
                                              ),
                                              SizedBox(width: 8.w),
                                              Icon(Icons.keyboard_arrow_down_rounded, color: Colors.white, size: 18.sp),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Financial Summary Cards
                      SliverToBoxAdapter(
                        child: _buildFinancialSummary(contributions, transactions),
                      ),

                      // Filter Row
                      SliverToBoxAdapter(
                        child: Container(
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          child: SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            padding: EdgeInsets.symmetric(horizontal: 24.w),
                            child: Row(
                              children: [
                                _FilterChip(
                                  label: 'Semua',
                                  icon: Icons.grid_view_rounded,
                                  isSelected: _selectedFilter == 'all',
                                  onTap: () => setState(() => _selectedFilter = 'all'),
                                ),
                                SizedBox(width: 8.w),
                                _FilterChip(
                                  label: 'Pemasukan',
                                  icon: Icons.arrow_downward_rounded,
                                  isSelected: _selectedFilter == 'income',
                                  onTap: () => setState(() => _selectedFilter = 'income'),
                                ),
                                SizedBox(width: 8.w),
                                _FilterChip(
                                  label: 'Iuran',
                                  icon: Icons.payments_rounded,
                                  isSelected: _selectedFilter == 'contribution',
                                  onTap: () => setState(() => _selectedFilter = 'contribution'),
                                ),
                                SizedBox(width: 8.w),
                                _FilterChip(
                                  label: 'Arisan',
                                  icon: Icons.emoji_events_rounded,
                                  isSelected: _selectedFilter == 'arisan',
                                  onTap: () => setState(() => _selectedFilter = 'arisan'),
                                ),
                                SizedBox(width: 8.w),
                                _FilterChip(
                                  label: 'Pengeluaran',
                                  icon: Icons.outbox_rounded,
                                  isSelected: _selectedFilter == 'expense',
                                  onTap: () => setState(() => _selectedFilter = 'expense'),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      // Transaction List
                      SliverPadding(
                        padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 100.h),
                        sliver: _buildTransactionList(contributions, arisanList, transactions),
                      ),
                    ],
                  ),
                  floatingActionButton: RoleService(_currentUser).canManageFinances && _hasTransactionsInPeriod(contributions, arisanList, transactions)
                      ? Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16.r),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primaryColor.withOpacity(0.3),
                                blurRadius: 12,
                                offset: const Offset(0, 6),
                              ),
                            ],
                          ),
                          child: FloatingActionButton.extended(
                            onPressed: () {
                              if (_tenantId != null && _currentUser != null) {
                                showDialog(
                                  context: context,
                                  builder: (context) => TransactionInputDialog(
                                    tenantId: _tenantId!,
                                    userId: _currentUser!.id,
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.add_rounded, color: Colors.white),
                            label: Text('Catat Transaksi', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp, color: Colors.white)),
                            backgroundColor: Colors.transparent,
                            elevation: 0,
                            highlightElevation: 0,
                            splashColor: Colors.white24,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                          ),
                        )
                      : null,
                );
              },
            );
          },
        );
      },
    );
  }

  void _showMonthYearPicker() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28.r))),
      builder: (context) => Container(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Pilih Periode', style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
            SizedBox(height: 20.h),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _selectedMonth,
                    decoration: InputDecoration(
                      labelText: 'Bulan',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    items: List.generate(12, (i) => i + 1).map((m) {
                      return DropdownMenuItem(value: m, child: Text(_getMonthName(m)));
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedMonth = v);
                      if (mounted) Navigator.pop(context);
                    },
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _selectedYear,
                    decoration: InputDecoration(
                      labelText: 'Tahun',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                    ),
                    items: [DateTime.now().year - 1, DateTime.now().year, DateTime.now().year + 1].map((y) {
                      return DropdownMenuItem(value: y, child: Text('$y'));
                    }).toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedYear = v);
                      if (mounted) Navigator.pop(context);
                    },
                  ),
                ),
              ],
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }

  void _showExportOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).scaffoldBackgroundColor,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Handle
              Center(
                child: Container(
                  margin: EdgeInsets.only(top: 12.h),
                  width: 48.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.withOpacity(0.3),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              
              Padding(
                padding: EdgeInsets.fromLTRB(24.w, 24.h, 24.w, 32.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ekspor Laporan',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        letterSpacing: -0.5,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'Pilih format laporan keuangan yang ingin Anda unduh.',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                    SizedBox(height: 24.h),
                    
                    _buildExportItem(
                      icon: Icons.picture_as_pdf_rounded,
                      color: Colors.red.shade600,
                      title: 'Laporan PDF',
                      subtitle: 'Format resmi, cocok untuk dicetak & dibagikan.',
                      badge: 'POPULER',
                      onTap: () {
                        Navigator.pop(context);
                        _exportPdf();
                      },
                    ),
                    SizedBox(height: 16.h),
                    
                    _buildExportItem(
                      icon: Icons.table_view_rounded,
                      color: Colors.green.shade600,
                      title: 'Laporan Excel',
                      subtitle: 'Data lengkap, cocok untuk analisis lebih lanjut.',
                      onTap: () {
                        Navigator.pop(context);
                        _exportExcel();
                      },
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

  Widget _buildExportItem({
    required IconData icon, 
    required Color color, 
    required String title, 
    required String subtitle, 
    required VoidCallback onTap,
    String? badge,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: Colors.grey.withOpacity(0.1)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.03),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, color: color, size: 28.sp),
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
                          title,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16.sp,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (badge != null) ...[
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: color.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(color: color.withOpacity(0.2)),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              fontSize: 9.sp,
                              fontWeight: FontWeight.bold,
                              color: color,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            Icon(Icons.arrow_forward_ios_rounded, size: 16.sp, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  bool _hasTransactionsInPeriod(List<ContributionModel> contributions, List<ArisanModel> arisanList, List<TransactionModel> transactions) {
     final start = DateTime(_selectedYear, _selectedMonth, 1);
     final end = DateTime(_selectedYear, _selectedMonth + 1, 0);

     // Check Contribution
     if (_selectedFilter == 'all' || _selectedFilter == 'contribution') {
        for (var c in contributions) {
           final date = c.paidAt ?? c.periodDate;
           if (date.year == _selectedYear && date.month == _selectedMonth) return true;
        }
     }

     // Check Arisan
     if (_selectedFilter == 'all' || _selectedFilter == 'arisan') {
       for (var arisan in arisanList) {
          for (var round in arisan.rounds) {
             if (round.drawDate.year == _selectedYear && round.drawDate.month == _selectedMonth) return true;
          }
       }
     }

     // Check Transactions
     for (var tx in transactions) {
        bool shouldInclude = false;
        if (_selectedFilter == 'all') shouldInclude = true;
        if (_selectedFilter == 'income' && tx.type == TransactionType.deposit) shouldInclude = true;
        if (_selectedFilter == 'expense' && tx.type == TransactionType.expense) shouldInclude = true;
        
        if (shouldInclude) {
           if (tx.createdAt.year == _selectedYear && tx.createdAt.month == _selectedMonth) return true;
        }
     }

     return false;
  }

  Widget _buildFinancialSummary(List<ContributionModel> contributions, List<TransactionModel> transactions) {
    double income = 0;
    double expense = 0;
    
    for (var c in contributions) {
      final date = c.paidAt ?? c.periodDate;
      if (date.year == _selectedYear && date.month == _selectedMonth) {
        income += c.totalAmount;
      }
    }

    for (var tx in transactions) {
      if (tx.createdAt.year == _selectedYear && tx.createdAt.month == _selectedMonth) {
        if (tx.type == TransactionType.deposit) income += tx.amount;
        if (tx.type == TransactionType.expense) expense += tx.amount;
      }
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(24.w, 24.h, 24.w, 12.h),
      child: Row(
        children: [
          _SummaryMiniCard(
            label: 'Pemasukan',
            amount: income,
            color: AppTheme.successColor,
            icon: Icons.arrow_downward_rounded,
          ),
          SizedBox(width: 12.w),
          _SummaryMiniCard(
            label: 'Pengeluaran',
            amount: expense,
            color: Colors.red,
            icon: Icons.arrow_upward_rounded,
          ),
        ],
      ),
    );
  }

  Widget _buildTransactionList(
    List<ContributionModel> contributions, 
    List<ArisanModel> arisanList, 
    List<TransactionModel> transactions
  ) {
    List<Map<String, dynamic>> combinedList = [];

    // Contributions
    if (_selectedFilter == 'all' || _selectedFilter == 'contribution') {
      for (var c in contributions) {
        combinedList.add({
          'name': c.memberName,
          'type': 'contribution',
          'amount': c.totalAmount,
          'date': c.paidAt ?? c.periodDate,
          'details': 'Iuran ${DateFormat('MMMM yyyy', 'id_ID').format(c.periodDate)}',
        });
      }
    }

    // Arisan
    if (_selectedFilter == 'all' || _selectedFilter == 'arisan') {
      for (var arisan in arisanList) {
        for (var round in arisan.rounds) {
          combinedList.add({
            'name': round.winnerName,
            'type': 'arisan_win',
            'amount': arisan.totalPot,
            'date': round.drawDate,
            'details': 'Menang Arisan: ${arisan.name}',
          });
        }
      }
    }

    // Transactions
    for (var tx in transactions) {
      bool shouldInclude = false;
      if (_selectedFilter == 'all') {
        shouldInclude = tx.type == TransactionType.expense || tx.type == TransactionType.deposit;
      } else if (_selectedFilter == 'expense') {
        shouldInclude = tx.type == TransactionType.expense;
      } else if (_selectedFilter == 'income') {
        shouldInclude = tx.type == TransactionType.deposit;
      }

      if (shouldInclude) {
        combinedList.add({
          'name': tx.type == TransactionType.expense ? 'Pengeluaran Kas' : 'Pemasukan Lainnya',
          'type': tx.type == TransactionType.expense ? 'expense' : 'deposit',
          'amount': tx.amount,
          'date': tx.createdAt,
          'details': tx.description,
          'proofUrl': tx.proofUrl,
        });
      }
    }

    // Sort safely
    combinedList.sort((a, b) {
      final dateA = a['date'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0);
      final dateB = b['date'] as DateTime? ?? DateTime.fromMillisecondsSinceEpoch(0);
      return dateB.compareTo(dateA);
    });
    
    // Final period filter
    combinedList = combinedList.where((tx) {
      final date = tx['date'] as DateTime?;
      if (date == null) return false;
      return date.year == _selectedYear && date.month == _selectedMonth;
    }).toList();
    
    if (combinedList.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.receipt_long_rounded, size: 64.sp, color: Colors.grey.withOpacity(0.3)),
              SizedBox(height: 16.h),
              Text(
                'Belum ada transaksi di periode ini', 
                style: TextStyle(color: Colors.grey, fontSize: 14.sp)
              ),
              if (_currentUser?.isBendahara == true) ...[
                SizedBox(height: 24.h),
                Container(
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(30.r),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withOpacity(0.3),
                        blurRadius: 12,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: ElevatedButton(
                    onPressed: () {
                      if (_tenantId != null && _currentUser != null) {
                        showDialog(
                          context: context,
                          builder: (context) => TransactionInputDialog(
                            tenantId: _tenantId!,
                            userId: _currentUser!.id,
                          ),
                        );
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.transparent,
                      shadowColor: Colors.transparent,
                      padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30.r)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, color: Colors.white, size: 20.sp),
                        SizedBox(width: 8.w),
                        Text(
                          'Catat Transaksi',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14.sp,
                            color: Colors.white
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      );
    }

    return SliverList(
      delegate: SliverChildBuilderDelegate(
        (context, index) {
          // Add Ads every 10 elements
          if ((index + 1) % 11 == 0 && index != 0) {
            return const Padding(
              padding: EdgeInsets.only(bottom: 16.0),
              child: NativeAdWidget(),
            );
          }
          
          final displayIndex = index - (index ~/ 11);
          if (displayIndex < combinedList.length) {
            return _buildTransactionTile(combinedList[displayIndex]);
          }
          return const SizedBox.shrink();
        },
        childCount: combinedList.length + (combinedList.length ~/ 10),
      ),
    );
  }

  Widget _buildTransactionTile(Map<String, dynamic> tx) {
    final type = tx['type'] as String? ?? 'other';
    final amount = (tx['amount'] ?? 0.0).toDouble();
    final date = tx['date'] as DateTime? ?? DateTime.now();
    final details = tx['details'] as String?;
    final name = tx['name'] as String? ?? 'Transaksi';

    String typeLabel;
    IconData typeIcon;
    Color typeColor;
    bool isCredit = true;

    switch (type) {
      case 'contribution':
        typeLabel = 'Iuran Kas';
        typeIcon = Icons.payments_rounded;
        typeColor = AppTheme.successColor;
        break;
      case 'arisan_win':
        typeLabel = 'Menang Arisan';
        typeIcon = Icons.emoji_events_rounded;
        typeColor = Colors.amber.shade700;
        isCredit = false;
        break;
      case 'expense':
        typeLabel = 'Pengeluaran';
        typeIcon = Icons.outbox_rounded;
        typeColor = Colors.red;
        isCredit = false;
        break;
      case 'deposit':
        typeLabel = 'Pemasukan';
        typeIcon = Icons.savings_rounded;
        typeColor = Colors.blue;
        isCredit = true;
        break;
      default:
        typeLabel = 'Lainnya';
        typeIcon = Icons.receipt_long_rounded;
        typeColor = Colors.grey;
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withOpacity(0.03) : Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          if (!isDark)
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4)),
        ],
        border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade100),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => showDialog(context: context, builder: (context) => TransactionDetailDialog(transaction: tx)),
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Container(
                    width: 52.w,
                    height: 52.w,
                    decoration: BoxDecoration(
                      color: typeColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(16.r),
                    ),
                    child: Icon(typeIcon, color: typeColor, size: 24.sp),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp, color: isDark ? Colors.white : Colors.black87),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 4.h),
                        Text(
                          details ?? typeLabel,
                          style: TextStyle(fontSize: 12.sp, color: isDark ? Colors.grey[400] : Colors.grey[600]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        SizedBox(height: 4.h),
                        Row(
                          children: [
                            Icon(Icons.access_time_rounded, size: 12.sp, color: Colors.grey),
                            SizedBox(width: 4.w),
                            Text(dateFormat.format(date), style: TextStyle(fontSize: 10.sp, color: Colors.grey)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${isCredit ? '+' : '-'}${currencyFormat.format(amount)}',
                        style: TextStyle(
                          color: isCredit ? AppTheme.successColor : Colors.red,
                          fontWeight: FontWeight.w900,
                          fontSize: 15.sp,
                        ),
                      ),
                      Container(
                        margin: EdgeInsets.only(top: 4.h),
                        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: (isCredit ? AppTheme.successColor : Colors.red).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          isCredit ? 'PEMASUKAN' : 'PENGELUARAN',
                          style: TextStyle(
                            fontSize: 9.sp,
                            fontWeight: FontWeight.bold,
                            color: isCredit ? AppTheme.successColor : Colors.red,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SummaryMiniCard extends StatelessWidget {
  final String label;
  final double amount;
  final Color color;
  final IconData icon;

  const _SummaryMiniCard({required this.label, required this.amount, required this.color, required this.icon});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final currencyFormat = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

    return Expanded(
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withOpacity(0.05) : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade100),
          boxShadow: [
            if (!isDark)
              BoxShadow(color: Colors.black.withOpacity(0.02), blurRadius: 10, offset: const Offset(0, 4)),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(6.w),
                  decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(icon, color: color, size: 14.sp),
                ),
                SizedBox(width: 8.w),
                Text(label, style: TextStyle(fontSize: 11.sp, color: Colors.grey, fontWeight: FontWeight.w600)),
              ],
            ),
            SizedBox(height: 12.h),
            FittedBox(
              child: Text(
                currencyFormat.format(amount),
                style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w900, color: isDark ? Colors.white : Colors.black87),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FilterChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({required this.label, required this.icon, required this.isSelected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: isSelected 
            ? AppTheme.primaryColor 
            : (isDark ? Colors.white.withOpacity(0.05) : Colors.white),
          borderRadius: BorderRadius.circular(14.r),
          border: Border.all(
            color: isSelected ? AppTheme.primaryColor : (isDark ? Colors.white10 : Colors.grey.shade200),
          ),
          boxShadow: [
            if (isSelected) 
              BoxShadow(color: AppTheme.primaryColor.withOpacity(0.2), blurRadius: 8, offset: const Offset(0, 4)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 16.sp, color: isSelected ? Colors.white : (isDark ? Colors.grey[400] : Colors.grey[600])),
            SizedBox(width: 8.w),
            Text(
              label,
              style: TextStyle(
                color: isSelected ? Colors.white : (isDark ? Colors.grey[300] : Colors.grey[700]),
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                fontSize: 13.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
