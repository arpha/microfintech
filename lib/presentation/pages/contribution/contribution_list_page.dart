import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/data/models/audit_log_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/pdf_report_service.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/services/ad_service.dart';
import 'package:microfintech/services/tenant_service.dart';

class ContributionListPage extends StatefulWidget {
  const ContributionListPage({super.key});

  @override
  State<ContributionListPage> createState() => _ContributionListPageState();
}

class _ContributionListPageState extends State<ContributionListPage>
    with SingleTickerProviderStateMixin {
  final _firestoreService = FirestoreService();
  final _pdfService = PdfReportService();
  String? _tenantId;
  String? _tenantName;
  UserModel? _currentUser;
  TenantModel? _tenant;
  RoleService? _roleService;
  late TabController _tabController;
  ContributionStatus? _filterStatus;
  List<ContributionStatus>? _filterStatuses;
  
  bool _isSelectionMode = false;
  final Set<String> _selectedIds = {};
  
  // Search functionality
  final TextEditingController _searchController = TextEditingController();
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _tabController.addListener(() {
      setState(() {
        switch (_tabController.index) {
          case 0:
            _filterStatus = null;
            break;
          case 1:
            _filterStatus = ContributionStatus.paid;
            break;
          case 2:
            _filterStatus = null;
            _filterStatuses = [
              ContributionStatus.pending,
              ContributionStatus.submitted,
              ContributionStatus.rejected,
              ContributionStatus.late,
              ContributionStatus.missed,
            ];
            break;
        }
        if (_tabController.index != 2) {
          _filterStatuses = null;
        }
        _isSelectionMode = false;
        _selectedIds.clear();
      });
    });
    _loadTenantId();
  }

  @override
  void dispose() {
    _tabController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Widget _buildFieldLabel(String label, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 14.sp, color: Colors.blue.shade700),
        SizedBox(width: 4.w),
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11.sp,
              fontWeight: FontWeight.bold,
              color: Colors.grey[700],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  InputDecoration _buildInputDecoration(String hint, {bool isDense = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      filled: true,
      fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade50,
      isDense: isDense,
      contentPadding: EdgeInsets.symmetric(horizontal: isDense ? 4.w : 16.w, vertical: isDense ? 6.h : 12.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade200),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.grey.shade200),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide(color: Colors.blue.shade300, width: 1.5),
      ),
    );
  }

  Future<void> _loadTenantId() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final prefs = await SharedPreferences.getInstance();
      String? tenantId = prefs.getString('selected_tenant_id');
      
      // Fallback to fetch from user profile if not in prefs
      tenantId ??= await _firestoreService.getUserTenantId(uid);
      
      if (tenantId != null) {
        final tenant = await _firestoreService.getTenant(tenantId);
        final user = await _firestoreService.getCurrentUser(tenantId, uid);
        if (mounted) {
          setState(() {
            _tenantId = tenantId;
            _tenant = tenant;
            _tenantName = tenant?.name ?? 'Paguyuban';
            _currentUser = user;
            _roleService = RoleService(user);
          });
          
          if (_roleService?.isAdmin ?? false) {
            await _autoGenerateCurrentMonth();
          }
        }
      }
    }
  }

  Future<void> _autoGenerateCurrentMonth() async {
    if (_tenantId == null) return;
    
    final now = DateTime.now();
    try {
      // Need to adjust logic for auto generate based on frequency (requires async fetch)
      // For now, let's keep it simple or remove auto-gen if frequency is complex
      // Or better, just don't auto-gen here since we moved to server-side daily checks largely.
      // But if we want to keep it:
      final tenant = await _firestoreService.getTenant(_tenantId!);
      final frequency = tenant?.config.contributionFrequency ?? 'monthly';
      
      DateTime periodDate;
      if (frequency == 'weekly') {
        // Monday of this week
        periodDate = now.subtract(Duration(days: now.weekday - 1));
        periodDate = DateTime(periodDate.year, periodDate.month, periodDate.day);
      } else if (frequency == 'monthly') {
        periodDate = DateTime(now.year, now.month, 1);
      } else {
         periodDate = DateTime(now.year, 1, 1);
      }

      await _generateContributions(periodDate);
    } catch (e) {
      debugPrint('Auto-generate: $e');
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
      const SnackBar(content: Text('Menyiapkan laporan PDF...')),
    );
    
    final contributions = await _firestoreService
        .getContributionsStream(_tenantId!)
        .first;
    
    final now = DateTime.now();
    await _pdfService.generateContributionReport(
      tenantName: _tenantName ?? 'Paguyuban',
      contributions: contributions,
      periodStart: DateTime(now.year, now.month, 1),
      periodEnd: DateTime(now.year, now.month + 1, 0),
    );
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
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(28.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.3),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(28.r),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Header with Gradient
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.symmetric(vertical: 24.h),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: isDark 
                          ? [Colors.blue.shade900, Colors.blue.shade700]
                          : [Colors.blue.shade700, Colors.blue.shade500],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                    ),
                    child: Column(
                      children: [
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.stars_rounded, color: Colors.amber, size: 42.sp),
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          'Buka Fitur Premium',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 20.sp,
                            fontWeight: FontWeight.bold,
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
                        _buildPremiumFeatureItem('Laporan Keuangan Excel Profesional', isDark),
                        SizedBox(height: 12.h),
                        _buildPremiumFeatureItem('Pengingat Iuran via WhatsApp', isDark),
                        SizedBox(height: 12.h),
                        _buildPremiumFeatureItem('Bebas Iklan untuk Semua Anggota', isDark),
                        SizedBox(height: 24.h),
                        Text(
                          'Aktifkan PRO untuk akses profesional & kenyamanan grup.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: isDark ? Colors.grey[400] : Colors.grey[600],
                            fontStyle: FontStyle.italic,
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  // Buttons
                  Padding(
                    padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.h),
                    child: Column(
                      children: [
                        Container(
                          width: double.infinity,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16.r),
                            gradient: LinearGradient(
                              colors: [AppTheme.primaryColor, Colors.blue.shade700],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: AppTheme.primaryColor.withOpacity(0.3),
                                blurRadius: 10,
                                offset: const Offset(0, 4),
                              ),
                            ],
                          ),
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(context);
                              context.push('/tenant-settings?action=upgrade');
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                            ),
                            child: const Text('Pelajari Lebih Lanjut', style: TextStyle(fontWeight: FontWeight.bold)),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            'Nanti Saja',
                            style: TextStyle(
                              color: isDark ? Colors.grey[500] : Colors.grey[600],
                              fontWeight: FontWeight.w500,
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
        );
      },
    );
  }

  Widget _buildPremiumFeatureItem(String text, bool isDark) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(4.w),
          decoration: BoxDecoration(
            color: Colors.green.withOpacity(0.1),
            shape: BoxShape.circle,
          ),
          child: Icon(Icons.check_circle_rounded, color: Colors.green, size: 18.sp),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _roleService?.isAdmin ?? false;
    final linkedMemberId = _roleService?.linkedMemberId;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(isAdmin ? 'Iuran Kas (Admin)' : 'Tagihan Saya'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        actions: isAdmin ? [
          if (_roleService?.canManageFinances ?? false) ...[
            IconButton(
              icon: const Icon(Icons.message_outlined),
              tooltip: 'Kirim Reminder WA',
              onPressed: () {
                _showWaReminderDialog();
              },
            ),
            IconButton(
              icon: const Icon(Icons.add_box_outlined),
              tooltip: 'Input Manual/Advance',
              onPressed: () => _showManualEntryDialog(),
            ),
          ]
        ] : null,
      ),
      body: Stack(
        children: [
          // Background Header Gradient
          Container(
            height: 250.h,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.blue.shade800,
                  Colors.blue.shade600,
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

          Column(
            children: [
              SizedBox(height: 100.h), // Offset for AppBar
              
              // Custom Integrated Search & Tab Bar
              Container(
                margin: EdgeInsets.symmetric(horizontal: 16.w),
                padding: EdgeInsets.all(6.w),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(18.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.08),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    if (isAdmin) ...[
                      Container(
                        width: double.infinity,
                        height: 48.h,
                        padding: EdgeInsets.symmetric(horizontal: 14.w),
                        decoration: BoxDecoration(
                          color: isDark ? Colors.white.withOpacity(0.06) : Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.search_rounded,
                              color: isDark ? Colors.white70 : Colors.grey.shade600,
                              size: 22.sp,
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Center(
                                child: TextField(
                                  controller: _searchController,
                                  textAlignVertical: TextAlignVertical.center,
                                  style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
                                  decoration: InputDecoration(
                                    hintText: 'Cari nama anggota...',
                                    border: InputBorder.none,
                                    isDense: true,
                                    contentPadding: EdgeInsets.zero,
                                    hintStyle: TextStyle(
                                      fontSize: 13.5.sp,
                                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade500,
                                    ),
                                  ),
                                  onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                                ),
                              ),
                            ),
                            if (_searchQuery.isNotEmpty)
                              GestureDetector(
                                onTap: () {
                                  _searchController.clear();
                                  setState(() => _searchQuery = '');
                                },
                                child: Icon(
                                  Icons.cancel_rounded,
                                  color: Colors.grey.shade400,
                                  size: 18.sp,
                                ),
                              ),
                          ],
                        ),
                      ),
                      SizedBox(height: 8.h),
                    ],
                    Container(
                      height: 42.h,
                      padding: EdgeInsets.all(3.w),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      child: TabBar(
                        controller: _tabController,
                        indicatorSize: TabBarIndicatorSize.tab,
                        indicator: BoxDecoration(
                          borderRadius: BorderRadius.circular(12.r),
                          color: Colors.blue.shade600,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.shade600.withOpacity(0.3),
                              blurRadius: 8,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        labelColor: Colors.white,
                        unselectedLabelColor: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                        labelStyle: TextStyle(fontWeight: FontWeight.w700, fontSize: 13.sp),
                        unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.sp),
                        dividerColor: Colors.transparent,
                        tabs: const [
                          Tab(text: 'Semua'),
                          Tab(text: 'Lunas'),
                          Tab(text: 'Belum'),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              Expanded(
                child: _tenantId == null
                    ? const Center(child: CircularProgressIndicator())
                    : StreamBuilder<List<ContributionModel>>(
                        stream: _firestoreService.getContributionsStream(
                          _tenantId!,
                          status: _filterStatus,
                          statuses: _filterStatuses,
                        ),
                        builder: (context, snapshot) {
                          if (snapshot.connectionState == ConnectionState.waiting) {
                            return const Center(child: CircularProgressIndicator());
                          }

                          if (snapshot.hasError) {
                            return Center(child: Text('Error: ${snapshot.error}'));
                          }

                          var contributions = snapshot.data ?? [];
                          
                          if (!isAdmin && linkedMemberId != null) {
                            contributions = contributions
                                .where((c) => c.memberId == linkedMemberId)
                                .toList();
                          }
                          
                          // Apply search filter for admin
                          if (isAdmin && _searchQuery.isNotEmpty) {
                            contributions = contributions
                                .where((c) => c.memberName.toLowerCase().contains(_searchQuery))
                                .toList();
                          }

                          if (contributions.isEmpty) {
                            return _buildEmptyState();
                          }

                          return ListView.builder(
                            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 100.h),
                            itemCount: contributions.length,
                            itemBuilder: (context, index) {
                              final contrib = contributions[index];
                              final isSelected = _selectedIds.contains(contrib.id);
                              final isSelf = linkedMemberId != null && contrib.memberId == linkedMemberId;
                              
                              return _ContributionCard(
                                contribution: contrib,
                                isSelectionMode: _isSelectionMode,
                                isSelected: isSelected,
                                onLongPress: () {
                                  if ((isAdmin && !isSelf) || !contrib.needsPayment) return;
                                  setState(() {
                                    _isSelectionMode = true;
                                    _selectedIds.add(contrib.id);
                                  });
                                },
                                onTap: () {
                                  if (_isSelectionMode) {
                                    if ((isAdmin && !isSelf) || !contrib.needsPayment) return;
                                    setState(() {
                                      if (isSelected) {
                                        _selectedIds.remove(contrib.id);
                                        if (_selectedIds.isEmpty) {
                                          _isSelectionMode = false;
                                        }
                                      } else {
                                        _selectedIds.add(contrib.id);
                                      }
                                    });
                                  } 
                                },
                                onConfirmPayment: (_roleService?.canManageFinances ?? false) ? () => _showPaymentDialog(contrib) : null,
                                onSubmitPayment: (isSelf && contrib.needsPayment && !_isSelectionMode)
                                    ? () => context.push('/submit-payment/${contrib.id}/$_tenantId')
                                    : null,
                                 onDownloadReceipt: contrib.isPaid
                                    ? () {
                                        _pdfService.generateReceipt(
                                          tenantName: _tenantName ?? 'Paguyuban',
                                          contribution: contrib,
                                        );
                                      }
                                    : null,
                                onDelete: (_roleService?.canManageFinances ?? false) && !contrib.isPaid
                                    ? () => _showDeleteDialog(contrib)
                                    : null,
                                 onRollback: (_roleService?.canManageFinances ?? false) && contrib.isPaid && contrib.paymentMethod != PaymentMethod.midtrans
                                    ? () => _showRollbackDialog(contrib)
                                    : null,
                                onViewHistory: () {
                                   if (_tenantId != null) {
                                     context.push(Uri(path: '/audit-logs', queryParameters: {
                                       'tenantId': _tenantId!,
                                       'memberId': contrib.memberId,
                                     }).toString());
                                   }
                                },
                              );
                            },
                          );
                        },
                      ),
              ),
            ],
          ),
        ],
      ),
      floatingActionButton: _isSelectionMode && _selectedIds.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () {
                final selectedList = _selectedIds.toList();
                context.push('/submit-payment/bulk/$_tenantId', extra: selectedList);
              },
              label: Text('Bayar (${_selectedIds.length})'),
              icon: const Icon(Icons.payment),
              backgroundColor: Colors.blue.shade700,
            )
          : null,
    );
  }

  Widget _buildEmptyState() {
    final isAdmin = _roleService?.isAdmin ?? false;
    
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.receipt_long_outlined,
            size: 80.sp,
            color: Colors.grey.withValues(alpha: 0.5),
          ),
          SizedBox(height: 16.h),
          Text(
            'Belum ada iuran',
            style: TextStyle(fontSize: 18.sp, color: Colors.grey),
          ),
          SizedBox(height: 8.h),
          Text(
            isAdmin 
                ? 'Tap tombol + untuk buat tagihan iuran bulan ini'
                : 'Belum ada tagihan untuk Anda',
            style: TextStyle(fontSize: 14.sp, color: Colors.grey),
          ),
            if (_roleService?.canManageFinances ?? false) ...[
              SizedBox(height: 24.h),
              ElevatedButton.icon(
                onPressed: () => _showGenerateDialog(),
                icon: const Icon(Icons.add),
                label: const Text('Buat Tagihan'),
              ),
            ],
        ],
      ),
    );
  }

  void _showGenerateDialog() async {
    // 1. Fetch tenant config first to determine frequency
    final tenant = await _firestoreService.getTenant(_tenantId!);
    if (tenant == null) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Error: Tenant tidak ditemukan')),
        );
      }
      return;
    }

    final frequency = tenant.config.contributionFrequency; // 'weekly', 'monthly', 'yearly'
    
    // Default values
    final now = DateTime.now();
    
    // For Monthly/Yearly
    int selectedMonth = now.month;
    int selectedYear = now.year;
    
    // For Weekly
    // Default to this week's Monday
    DateTime selectedDate = now.subtract(Duration(days: now.weekday - 1));
    selectedDate = DateTime(selectedDate.year, selectedDate.month, selectedDate.day);

    bool isLoading = false;

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Buat Tagihan Iuran ${frequency[0].toUpperCase()}${frequency.substring(1)}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Buat tagihan iuran untuk semua anggota aktif',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey),
              ),
              SizedBox(height: 16.h),
              
              if (frequency == 'weekly') ...[
                ListTile(
                  title: const Text('Pilih Tanggal Mulai (Senin)'),
                  subtitle: Text(
                    '${selectedDate.day}/${selectedDate.month}/${selectedDate.year}',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  trailing: const Icon(Icons.calendar_today),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                      selectableDayPredicate: (day) => day.weekday == DateTime.monday,
                      builder: (context, child) {
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        return Theme(
                          data: Theme.of(context).copyWith(
                            colorScheme: ColorScheme.fromSeed(
                              seedColor: AppTheme.primaryColor,
                              brightness: isDark ? Brightness.dark : Brightness.light,
                            ).copyWith(
                              primary: AppTheme.primaryColor,
                              onPrimary: Colors.white,
                            ),
                          ),
                          child: child!,
                        );
                      },
                    );
                    if (picked != null) {
                      setDialogState(() => selectedDate = picked);
                    }
                  },
                  shape: RoundedRectangleBorder(
                    side: BorderSide(color: Colors.grey.shade400),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                ),
              ] else if (frequency == 'monthly') ...[
                DropdownButtonFormField<int>(
                  value: selectedMonth,
                  decoration: const InputDecoration(
                    labelText: 'Bulan',
                    border: OutlineInputBorder(),
                  ),
                  items: List.generate(12, (i) => i + 1).map((m) {
                    return DropdownMenuItem(
                      value: m,
                      child: Text(_getMonthName(m)),
                    );
                  }).toList(),
                  onChanged: (v) => setDialogState(() => selectedMonth = v!),
                ),
                SizedBox(height: 12.h),
                DropdownButtonFormField<int>(
                  value: selectedYear,
                  decoration: const InputDecoration(
                    labelText: 'Tahun',
                    border: OutlineInputBorder(),
                  ),
                  items: [now.year - 1, now.year, now.year + 1].map((y) {
                    return DropdownMenuItem(value: y, child: Text('$y'));
                  }).toList(),
                  onChanged: (v) => setDialogState(() => selectedYear = v!),
                ),
              ] else if (frequency == 'yearly') ...[
                DropdownButtonFormField<int>(
                  value: selectedYear,
                  decoration: const InputDecoration(
                    labelText: 'Tahun',
                    border: OutlineInputBorder(),
                  ),
                  items: [now.year - 1, now.year, now.year + 1].map((y) {
                    return DropdownMenuItem(value: y, child: Text('$y'));
                  }).toList(),
                  onChanged: (v) => setDialogState(() => selectedYear = v!),
                ),
              ],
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
                      setDialogState(() => isLoading = true);
                      try {
                        DateTime periodDate;
                        
                        if (frequency == 'weekly') {
                          periodDate = selectedDate;
                        } else if (frequency == 'monthly') {
                          periodDate = DateTime(selectedYear, selectedMonth, 1);
                        } else { // yearly
                          periodDate = DateTime(selectedYear, 1, 1);
                        }

                        await _generateContributions(periodDate);
                        
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Tagihan berhasil dibuat')),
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
                  : const Text('Buat'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateContributions(DateTime periodDate) async {
    final tenant = await _firestoreService.getTenant(_tenantId!);
    if (tenant == null) throw 'Tenant tidak ditemukan';

    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final users = await _firestoreService.getUsersStream(_tenantId!).first;
    final userMap = {for (var u in users) u.id: u};
    
    // Check if member joined before this period AND is mandatory (using combined truth)
    final eligibleMembers = members.where((m) {
      final linkedUser = m.linkedUserId != null ? userMap[m.linkedUserId] : null;
      final isMandatory = linkedUser != null 
        ? linkedUser.contributionType == UserContributionType.mandatory
        : m.contributionType == MemberContributionType.mandatory;

      return m.isActive && 
        isMandatory &&
        (m.joinedAt.isBefore(periodDate) || m.joinedAt.isAtSameMomentAs(periodDate));
    }).toList();

    if (eligibleMembers.isEmpty) throw 'Tidak ada anggota yang eligible untuk periode ini';

    // Calculate due date based on frequency
    final frequency = tenant.config.contributionFrequency;
    DateTime dueDate;
    
    if (frequency == 'weekly') {
       final dueDays = tenant.config.contributionDueDay; // Default 7 if needed, but handled in logic
       dueDate = periodDate.add(Duration(days: dueDays));
    } else if (frequency == 'monthly') {
       final dueDay = tenant.config.contributionDueDay;
       dueDate = DateTime(periodDate.year, periodDate.month, dueDay);
    } else { // yearly
       final dueMonth = tenant.config.contributionDueMonth ?? 1;
       final dueDay = tenant.config.contributionDueDay;
       dueDate = DateTime(periodDate.year, dueMonth, dueDay);
    }

    final existingContributionsSnapshot = await _firestoreService.getContributionsStream(
      _tenantId!,
    ).first;

    final existingMemberIds = existingContributionsSnapshot
        .where((c) => 
          c.periodDate.year == periodDate.year && 
          c.periodDate.month == periodDate.month &&
          c.periodDate.day == periodDate.day
        )
        .map((c) => c.memberId)
        .toSet();

    int generatedCount = 0;
    
    // Get the current unique code counter from tenant config
    int uniqueCodeCounter = tenant.config.uniqueCodeCounter;

    for (final member in eligibleMembers) {
      if (existingMemberIds.contains(member.id)) {
        continue;
      }

      // Increment and assign unique code (loops 1-99)
      uniqueCodeCounter++;
      final uniqueCode = ((uniqueCodeCounter - 1) % 99) + 1;

      final contribution = ContributionModel(
        id: '',
        memberId: member.id,
        memberName: member.name,
        tenantId: _tenantId!,
        amount: member.customContributionAmount ?? tenant.config.contributionAmount,
        periodDate: periodDate,
        dueDate: dueDate,
        status: ContributionStatus.pending,
        uniqueCode: 0, // Eliminated as requested
      );
      await _firestoreService.createContribution(_tenantId!, contribution);
      generatedCount++;
    }
    
    // Update unique code counter in tenant config if we generated any contributions
    if (generatedCount > 0) {
      await _firestoreService.updateTenantUniqueCodeCounter(_tenantId!, uniqueCodeCounter);
    }
  }



  void _showPaymentDialog(ContributionModel contribution) {
    final notesController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxWidth: 420.w),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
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
                          child: Icon(Icons.check_circle_rounded, color: Colors.white, size: 28.sp),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Konfirmasi Pembayaran',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Verifikasi setoran anggota',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 12.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLoading)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                      ],
                    ),
                  ),

                  // Content
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(24.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Member info card
                          Container(
                            padding: EdgeInsets.all(16.w),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.02) : Colors.grey.shade50,
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
                            ),
                            child: Column(
                              children: [
                                _buildInfoRow(Icons.person_rounded, 'Anggota', contribution.memberName, isDark),
                                SizedBox(height: 10.h),
                                _buildInfoRow(Icons.calendar_month_rounded, 'Periode', _formatPeriod(contribution.periodDate), isDark),
                              ],
                            ),
                          ),
                          
                          SizedBox(height: 20.h),
                          
                          // Payment breakdown
                          _buildFieldLabel('Rincian Pembayaran', Icons.receipt_long_rounded),
                          SizedBox(height: 12.h),
                          _buildInfoRow(Icons.payments_outlined, 'Nominal Iuran', 'Rp ${_formatNumber(contribution.amount)}', isDark),
                          if (contribution.penaltyAmount != null && contribution.penaltyAmount! > 0) ...[
                            SizedBox(height: 8.h),
                            _buildInfoRow(Icons.error_outline_rounded, 'Denda', 'Rp ${_formatNumber(contribution.penaltyAmount!)}', isDark, valueColor: Colors.red),
                          ],

                          
                          SizedBox(height: 16.h),
                          Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey.shade200),
                          SizedBox(height: 16.h),
                          
                          // Total transfer card (Premium highlight)
                          Container(
                            padding: EdgeInsets.all(20.w),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: isDark 
                                  ? [Colors.blue.shade900.withOpacity(0.3), Colors.indigo.shade900.withOpacity(0.3)]
                                  : [Colors.blue.shade50, Colors.indigo.shade50],
                              ),
                              borderRadius: BorderRadius.circular(20.r),
                              border: Border.all(
                                color: isDark ? Colors.blue.withOpacity(0.2) : Colors.blue.shade100,
                              ),
                            ),
                            child: Column(
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      'TOTAL TRANSFER',
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.blue.shade700,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    _CopyButton(
                                      value: contribution.totalAmount.toStringAsFixed(0),
                                      color: Colors.blue.shade700,
                                    ),
                                  ],
                                ),
                                SizedBox(height: 8.h),
                                Text(
                                  'Rp ${_formatNumber(contribution.totalAmount)}',
                                  style: TextStyle(
                                    fontSize: 24.sp,
                                    fontWeight: FontWeight.w900,
                                    color: isDark ? Colors.white : Colors.indigo.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: 24.h),
                          _buildFieldLabel('Catatan Admin', Icons.notes_rounded),
                          SizedBox(height: 8.h),
                          TextField(
                            controller: notesController,
                            maxLines: 2,
                            decoration: _buildInputDecoration('Catatan tambahan (opsional)...'),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: isLoading ? null : () => Navigator.pop(context),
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
                              gradient: isLoading
                                ? null
                                : LinearGradient(colors: [Colors.green.shade600, Colors.green.shade800]),
                              color: isLoading ? Colors.grey[300] : null,
                              borderRadius: BorderRadius.circular(14.r),
                              boxShadow: isLoading
                                ? []
                                : [
                                    BoxShadow(
                                      color: Colors.green.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                            ),
                            child: ElevatedButton(
                              onPressed: isLoading
                                  ? null
                                  : () async {
                                      setDialogState(() => isLoading = true);
                                      try {
                                          await _firestoreService.markContributionAsPaid(
                                            _tenantId!, 
                                            contribution, 
                                            notesController.text.trim().isNotEmpty ? notesController.text.trim() : null,
                                          );
                                          
                                          // Show Interstitial Ad upon successful confirmation
                                          await AdService.instance.showInterstitialAd();

                                          if (mounted) {
                                            Navigator.pop(context);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text('Pembayaran ${contribution.memberName} berhasil'),
                                                backgroundColor: AppTheme.successColor,
                                                behavior: SnackBarBehavior.floating,
                                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                                              ),
                                            );
                                          }
                                      } catch (e) {
                                        setDialogState(() => isLoading = false);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Error: $e')),
                                        );
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: isLoading
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                                    )
                                  : Text(
                                      'Konfirmasi Lunas',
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
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  String _getMonthName(int month) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return months[month - 1];
  }

  String _formatPeriod(DateTime date) {
    return '${_getMonthName(date.month)} ${date.year}';
  }

  String _formatNumber(double number) {
    return number.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }

  void _showManualEntryDialog() {
    final now = DateTime.now();
    MemberModel? selectedMember;
    int startMonth = now.month;
    int startYear = now.year;
    int duration = 1;
    bool isPaid = false;
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxWidth: 420.w),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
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
                  // Premium Header
                  Container(
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade700, Colors.blue.shade900],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              child: Icon(Icons.edit_calendar_rounded, color: Colors.white, size: 24.sp),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Input Manual',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Buat tagihan/bayar muka',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.8),
                                      fontSize: 11.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isLoading)
                              IconButton(
                                icon: const Icon(Icons.close_rounded, color: Colors.white),
                                onPressed: () => Navigator.pop(context),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Form Content
                  Flexible(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(20.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildFieldLabel('Target Anggota', Icons.person_outline_rounded),
                          SizedBox(height: 4.h),
                          StreamBuilder<List<MemberModel>>(
                            stream: _firestoreService.getMembersStream(_tenantId!),
                            builder: (context, memberSnapshot) {
                              if (!memberSnapshot.hasData) return const LinearProgressIndicator();
                              
                              return StreamBuilder<List<UserModel>>(
                                stream: _firestoreService.getUsersStream(_tenantId!),
                                builder: (context, userSnapshot) {
                                  final users = userSnapshot.data ?? [];
                                  final userMap = {for (var u in users) u.id: u};
                                  
                                  final members = memberSnapshot.data!.where((m) {
                                    final linkedUser = m.linkedUserId != null ? userMap[m.linkedUserId] : null;
                                    final isMandatory = linkedUser != null 
                                      ? linkedUser.contributionType == UserContributionType.mandatory
                                      : m.contributionType == MemberContributionType.mandatory;
                                    
                                    return m.isActive && isMandatory;
                                  }).toList();

                                  return Autocomplete<MemberModel>(
                                    displayStringForOption: (option) => option.name,
                                    initialValue: TextEditingValue(text: selectedMember?.name ?? ''),
                                    optionsBuilder: (TextEditingValue textEditingValue) {
                                      if (textEditingValue.text.isEmpty) {
                                        return members;
                                      }
                                      return members.where((m) => 
                                        m.name.toLowerCase().contains(textEditingValue.text.toLowerCase())
                                      );
                                    },
                                    onSelected: (MemberModel selection) {
                                      setDialogState(() => selectedMember = selection);
                                    },
                                    fieldViewBuilder: (context, controller, focusNode, onFieldSubmitted) {
                                      return TextFormField(
                                        controller: controller,
                                        focusNode: focusNode,
                                        onFieldSubmitted: (value) => onFieldSubmitted(),
                                        decoration: _buildInputDecoration('Cari & pilih anggota...').copyWith(
                                          prefixIcon: Icon(Icons.person_search_rounded, size: 20.sp, color: Colors.blue.shade700),
                                          suffixIcon: Icon(Icons.arrow_drop_down_rounded, color: Colors.grey),
                                        ),
                                        style: TextStyle(fontSize: 14.sp),
                                      );
                                    },
                                    optionsViewBuilder: (context, onSelected, options) {
                                      return Align(
                                        alignment: Alignment.topLeft,
                                        child: Material(
                                          elevation: 4,
                                          borderRadius: BorderRadius.circular(12.r),
                                          color: isDark ? const Color(0xFF2A2A2A) : Colors.white,
                                          child: Container(
                                            width: 380.w - 40.w, // Match dialog width minus padding
                                            constraints: BoxConstraints(maxHeight: 200.h),
                                            child: ListView.builder(
                                              padding: EdgeInsets.zero,
                                              shrinkWrap: true,
                                              itemCount: options.length,
                                              itemBuilder: (BuildContext context, int index) {
                                                final MemberModel option = options.elementAt(index);
                                                return ListTile(
                                                  title: Text(option.name, style: TextStyle(fontSize: 13.sp)),
                                                  onTap: () => onSelected(option),
                                                  dense: true,
                                                );
                                              },
                                            ),
                                          ),
                                        ),
                                      );
                                    },
                                  );
                                },
                              );
                            },
                          ),
                          
                          SizedBox(height: 20.h),
                          Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Mulai Bulan', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                                    SizedBox(height: 2.h),
                                    DropdownButtonFormField<int>(
                                      value: startMonth,
                                      decoration: _buildInputDecoration('Bulan', isDense: true),
                                      isExpanded: true,
                                      isDense: true,
                                      padding: EdgeInsets.zero,
                                      selectedItemBuilder: (context) {
                                        return List.generate(12, (i) => i + 1).map((m) {
                                          return Text(
                                            _getMonthName(m),
                                            style: TextStyle(fontSize: 12.sp),
                                            overflow: TextOverflow.ellipsis,
                                          );
                                        }).toList();
                                      },
                                      items: List.generate(12, (i) => i + 1).map((m) {
                                        return DropdownMenuItem(value: m, child: Text(_getMonthName(m)));
                                      }).toList(),
                                      onChanged: (v) => setDialogState(() => startMonth = v!),
                                      iconSize: 14.sp,
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: 8.w),
                              SizedBox(
                                width: 100.w,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text('Tahun', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold, color: Colors.grey[700])),
                                    SizedBox(height: 2.h),
                                    DropdownButtonFormField<int>(
                                      value: startYear,
                                      decoration: _buildInputDecoration('Y', isDense: true),
                                      isExpanded: true,
                                      isDense: true,
                                      padding: EdgeInsets.zero,
                                      items: [now.year - 1, now.year, now.year + 1].map((y) {
                                        return DropdownMenuItem(value: y, child: Text('$y'));
                                      }).toList(),
                                      onChanged: (v) => setDialogState(() => startYear = v!),
                                      iconSize: 14.sp,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          
                          SizedBox(height: 20.h),
                          _buildFieldLabel('Durasi Pembayaran', Icons.timer_outlined),
                          SizedBox(height: 4.h),
                          TextFormField(
                            initialValue: duration.toString(),
                            keyboardType: TextInputType.number,
                            decoration: _buildInputDecoration('Berapa bulan?').copyWith(
                              helperText: 'Contoh: 12 untuk 1 tahun ke depan',
                              helperStyle: TextStyle(fontSize: 11.sp),
                            ),
                            onChanged: (v) => duration = int.tryParse(v) ?? 1,
                          ),
                          
                          SizedBox(height: 24.h),
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.blue.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(color: Colors.blue.withOpacity(0.1)),
                            ),
                            child: SwitchListTile(
                              title: Text(
                                'Tandai Langsung Lunas',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                'Gunakan jika anggota sudah membayar tunai',
                                style: TextStyle(fontSize: 11.sp),
                              ),
                              value: isPaid,
                              activeColor: Colors.blue.shade700,
                              contentPadding: EdgeInsets.zero,
                              onChanged: (v) => setDialogState(() => isPaid = v),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: isLoading ? null : () => Navigator.pop(context),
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
                              gradient: (isLoading || selectedMember == null)
                                ? null
                                : LinearGradient(colors: [Colors.blue.shade600, Colors.blue.shade800]),
                              color: (isLoading || selectedMember == null) ? Colors.grey[300] : null,
                              borderRadius: BorderRadius.circular(14.r),
                              boxShadow: (isLoading || selectedMember == null)
                                ? []
                                : [
                                    BoxShadow(
                                      color: Colors.blue.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                            ),
                            child: ElevatedButton(
                              onPressed: isLoading || selectedMember == null
                                  ? null
                                  : () async {
                                      setDialogState(() => isLoading = true);
                                      try {
                                        await _createManualContributions(
                                          member: selectedMember!,
                                          startMonth: startMonth,
                                          startYear: startYear,
                                          duration: duration,
                                          markAsPaid: isPaid,
                                        );
                                        if (mounted) {
                                          Navigator.pop(context);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text('Berhasil membuat $duration tagihan'),
                                              backgroundColor: AppTheme.successColor,
                                              behavior: SnackBarBehavior.floating,
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        setDialogState(() => isLoading = false);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Error: $e')),
                                        );
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: isLoading
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                                    )
                                  : Text(
                                      'PROSES SEKARANG',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 14.sp,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _createManualContributions({
    required MemberModel member,
    required int startMonth,
    required int startYear,
    required int duration,
    required bool markAsPaid,
  }) async {
    final tenant = await _firestoreService.getTenant(_tenantId!);
    if (tenant == null) throw 'Tenant tidak ditemukan';

    final existingSnapshot = await _firestoreService
        .getContributionsStream(_tenantId!, memberId: member.id)
        .first;

    int createdCount = 0;
    int skippedCount = 0;
    
    // Get the current unique code counter from tenant config
    int uniqueCodeCounter = tenant.config.uniqueCodeCounter;

    for (int i = 0; i < duration; i++) {
      int currentMonth = startMonth + i;
      int currentYear = startYear;
      
      while (currentMonth > 12) {
        currentMonth -= 12;
        currentYear++;
      }

      final periodDate = DateTime(currentYear, currentMonth, 1);
      
      final isDuplicate = existingSnapshot.any((c) => 
        c.periodDate.year == periodDate.year && 
        c.periodDate.month == periodDate.month
      );

      if (isDuplicate) {
        skippedCount++;
        continue;
      }

      final amount = member.customContributionAmount ?? tenant.config.contributionAmount;
      final dueDay = tenant.config.contributionDueDay;
      final dueDate = DateTime(currentYear, currentMonth, dueDay);
      
      // Increment and assign unique code (loops 1-99)
      uniqueCodeCounter++;
      final uniqueCode = ((uniqueCodeCounter - 1) % 99) + 1;

      final contribution = ContributionModel(
        id: '',
        memberId: member.id,
        memberName: member.name,
        tenantId: _tenantId!,
        amount: amount,
        periodDate: periodDate,
        dueDate: dueDate,
        status: markAsPaid ? ContributionStatus.paid : ContributionStatus.pending,
        paidAt: markAsPaid ? DateTime.now() : null,
        uniqueCode: 0, // Eliminated as requested
      );

      await _firestoreService.createContribution(_tenantId!, contribution);
      createdCount++;
    }
    
    // Update unique code counter in tenant config if we created any contributions
    if (createdCount > 0) {
      await _firestoreService.updateTenantUniqueCodeCounter(_tenantId!, uniqueCodeCounter);
    }

    if (createdCount == 0 && skippedCount > 0) {
      throw 'Semua periode yang dipilih sudah ada tagihannya.';
    }
  }

  void _showDeleteDialog(ContributionModel contribution) {
    final reasonController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxWidth: 420.w),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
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
                  // Premium Red/Destructive Header
                  Container(
                    padding: EdgeInsets.all(24.w),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.red.shade700, Colors.red.shade900],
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
                          child: Icon(Icons.delete_sweep_rounded, color: Colors.white, size: 28.sp),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Hapus Tagihan',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Hapus data tagihan dari sistem',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 12.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLoading)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                      ],
                    ),
                  ),

                  // Content
                  Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Target Information Card
                        Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withOpacity(0.02) : Colors.red.withOpacity(0.02),
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: isDark ? Colors.white10 : Colors.red.withOpacity(0.05),
                            ),
                          ),
                          child: Column(
                            children: [
                              _buildInfoRow(Icons.person_rounded, 'Anggota', contribution.memberName, isDark),
                              SizedBox(height: 12.h),
                              _buildInfoRow(Icons.calendar_today_rounded, 'Periode', _formatPeriod(contribution.periodDate), isDark),
                            ],
                          ),
                        ),
                        
                        SizedBox(height: 20.h),
                        
                        _buildFieldLabel('Alasan Penghapusan', Icons.error_outline_rounded),
                        SizedBox(height: 8.h),
                        TextField(
                          controller: reasonController,
                          maxLines: 2,
                          decoration: _buildInputDecoration('Contoh: Duplikat iuran atau salah input...'),
                        ),
                        
                        SizedBox(height: 16.h),
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(color: Colors.red.withOpacity(0.2)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.warning_rounded, size: 20.sp, color: Colors.red.shade800),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Text(
                                  'Peringatan: Data yang dihapus tidak dapat dipulihkan kembali!',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.red.shade900,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: isLoading ? null : () => Navigator.pop(context),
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
                              gradient: isLoading
                                ? null
                                : LinearGradient(colors: [Colors.red.shade600, Colors.red.shade800]),
                              color: isLoading ? Colors.grey[300] : null,
                              borderRadius: BorderRadius.circular(14.r),
                              boxShadow: isLoading
                                ? []
                                : [
                                    BoxShadow(
                                      color: Colors.red.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                            ),
                            child: ElevatedButton(
                              onPressed: isLoading
                                  ? null
                                  : () async {
                                      if (reasonController.text.trim().isEmpty) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Alasan penghapusan wajib diisi'),
                                            behavior: SnackBarBehavior.floating,
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                      
                                      setDialogState(() => isLoading = true);
                                      try {
                                        Navigator.pop(context);
                                        _performDelete(contribution, reasonController.text.trim());
                                      } catch (e) {
                                        setDialogState(() => isLoading = false);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Error: $e')),
                                        );
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: isLoading
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                                    )
                                  : Text(
                                      'Hapus Permanen',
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
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _performDelete(ContributionModel c, String reason) async {
    if (_tenantId == null) return;
    
    try {
      // 1. Delete Contribution
      await _firestoreService.deleteContribution(_tenantId!, c.id);

      // 2. Create Audit Log
      final currentUser = FirebaseAuth.instance.currentUser;
      final auditLog = AuditLogModel(
        id: '', // Auto-generated
        tenantId: _tenantId!,
        action: AuditAction.deleteContribution,
        targetType: 'contribution',
        targetId: c.memberId, // Associate with member for their history
        targetName: '${c.memberName} - ${_formatPeriod(c.periodDate)}',
        reason: reason,
        adminId: currentUser?.uid ?? 'unknown',
        adminName: currentUser?.displayName ?? 'Admin',
        createdAt: DateTime.now(),
      );
      await _firestoreService.createAuditLog(_tenantId!, auditLog);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tagihan berhasil dihapus')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menghapus: $e')),
        );
      }
    }
  }

  void _showProRequiredDialog(String feature) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
        title: Column(
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.amber.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.stars_rounded, color: Colors.amber[700], size: 40.sp),
            ),
            SizedBox(height: 16.h),
            Text(
              'Fitur Premium PRO',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp),
            ),
          ],
        ),
        content: Text(
          'Mohon maaf, fitur $feature hanya tersedia untuk grup dengan status Premium PRO. Upgrade sekarang untuk mendapatkan akses penuh.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
        ),
        actionsPadding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/tenant-settings?action=upgrade');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: const Text('Upgrade Sekarang', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Tutup', style: TextStyle(color: Colors.grey)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showRollbackDialog(ContributionModel contribution) {
    if (contribution.paymentMethod == PaymentMethod.midtrans) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Pembayaran otomatis (Virtual) tidak dapat dibatalkan verifikasinya.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    final reasonController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          
          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxWidth: 420.w),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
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
                  // Premium Amber/Warning Header
                  Container(
                    padding: EdgeInsets.all(24.w),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.amber.shade700, Colors.orange.shade900],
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
                          child: Icon(Icons.history_edu_rounded, color: Colors.white, size: 28.sp),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Batalkan Verifikasi',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Text(
                                'Kembalikan status ke "Belum Bayar"',
                                style: TextStyle(
                                  color: Colors.white.withOpacity(0.8),
                                  fontSize: 12.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (!isLoading)
                          IconButton(
                            icon: const Icon(Icons.close_rounded, color: Colors.white),
                            onPressed: () => Navigator.pop(context),
                          ),
                      ],
                    ),
                  ),

                  // Content
                  Padding(
                    padding: EdgeInsets.all(24.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Target Information Card
                        Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: isDark ? Colors.white.withOpacity(0.02) : Colors.blue.withOpacity(0.03),
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: isDark ? Colors.white10 : Colors.blue.withOpacity(0.1),
                            ),
                          ),
                          child: Column(
                            children: [
                              _buildInfoRow(Icons.person_rounded, 'Anggota', contribution.memberName, isDark),
                              SizedBox(height: 12.h),
                              _buildInfoRow(Icons.calendar_today_rounded, 'Periode', _formatPeriod(contribution.periodDate), isDark),
                            ],
                          ),
                        ),
                        
                        SizedBox(height: 20.h),
                        
                        _buildFieldLabel('Alasan Pembatalan', Icons.chat_bubble_outline_rounded),
                        SizedBox(height: 8.h),
                        TextField(
                          controller: reasonController,
                          maxLines: 2,
                          decoration: _buildInputDecoration('Contoh: Bukti transfer tidak valid...'),
                        ),
                        
                        SizedBox(height: 16.h),
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.red.withOpacity(0.05),
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(color: Colors.red.withOpacity(0.1)),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.warning_amber_rounded, size: 16.sp, color: Colors.red.shade700),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  'Tindakan ini akan tercatat di log riwayat dan member akan diminta bayar kembali.',
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: Colors.red.shade800,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: EdgeInsets.fromLTRB(24.w, 0, 24.w, 24.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: isLoading ? null : () => Navigator.pop(context),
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
                              gradient: isLoading
                                ? null
                                : LinearGradient(colors: [Colors.amber.shade700, Colors.orange.shade800]),
                              color: isLoading ? Colors.grey[300] : null,
                              borderRadius: BorderRadius.circular(14.r),
                              boxShadow: isLoading
                                ? []
                                : [
                                    BoxShadow(
                                      color: Colors.orange.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                            ),
                            child: ElevatedButton(
                              onPressed: isLoading
                                  ? null
                                  : () async {
                                      if (reasonController.text.trim().isEmpty) {
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            content: Text('Alasan pembatalan wajib diisi'),
                                            behavior: SnackBarBehavior.floating,
                                            backgroundColor: Colors.red,
                                          ),
                                        );
                                        return;
                                      }
                                      
                                      setDialogState(() => isLoading = true);
                                      try {
                                        Navigator.pop(context);
                                        _performRollback(contribution, reasonController.text.trim());
                                      } catch (e) {
                                        setDialogState(() => isLoading = false);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Error: $e')),
                                        );
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: isLoading
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                                    )
                                  : Text(
                                      'Batalkan Verifikasi',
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
                  ),
                ],
              ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, bool isDark, {Color? valueColor}) {
    return Row(
      children: [
        Icon(icon, size: 14.sp, color: Colors.blue.shade700),
        SizedBox(width: 8.w),
        Text(
          '$label:',
          style: TextStyle(
            fontSize: 12.sp,
            color: isDark ? Colors.grey[400] : Colors.grey[600],
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.bold,
              color: valueColor ?? (isDark ? Colors.white : Colors.black87),
            ),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }

  Future<void> _performRollback(ContributionModel c, String reason) async {
    if (_tenantId == null) return;

    try {
      // 1. Update Contribution Status to Pending
      final updatedContribution = c.copyWith(
        status: ContributionStatus.pending,
        paidAt: null, // Clear paid date
        verifiedBy: null,
      );
      
      // We need to handle null paidAt in copyWith or firestore update
      // FirestoreService.updateContribution handles full object update
      // Note: Model copyWith might strictly require non-null if not nullable in constructor for some fields, 
      // but paidAt is nullable.
      
      await _firestoreService.updateContribution(_tenantId!, updatedContribution);

      // 2. Create Audit Log
      final currentUser = FirebaseAuth.instance.currentUser;
      final auditLog = AuditLogModel(
        id: '',
        tenantId: _tenantId!,
        action: AuditAction.rollbackContribution,
        targetType: 'contribution',
        targetId: c.memberId,
        targetName: '${c.memberName} - ${_formatPeriod(c.periodDate)}',
        reason: reason,
        adminId: currentUser?.uid ?? 'unknown',
        adminName: currentUser?.displayName ?? 'Admin',
        createdAt: DateTime.now(),
      );
      await _firestoreService.createAuditLog(_tenantId!, auditLog);

      // Show Interstitial Ad upon successful rollback
      await AdService.instance.showInterstitialAd();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Verifikasi berhasil dibatalkan')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal rollback: $e')),
        );
      }
    }
  }





  void _showWaReminderDialog() async {
    if (_tenantId == null) return;

    // Get pending and rejected contributions (both are unpaid)
    final pendingContributions = await _firestoreService
        .getContributionsStream(_tenantId!, status: ContributionStatus.pending)
        .first;
    final rejectedContributions = await _firestoreService
        .getContributionsStream(_tenantId!, status: ContributionStatus.rejected)
        .first;
    
    // Combine pending and rejected
    final unpaidContributions = [...pendingContributions, ...rejectedContributions];

    if (unpaidContributions.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Tidak ada tagihan belum bayar')),
        );
      }
      return;
    }

    // Group by member
    final Map<String, List<ContributionModel>> memberBills = {};
    for (final c in unpaidContributions) {
      if (!memberBills.containsKey(c.memberId)) {
        memberBills[c.memberId] = [];
      }
      memberBills[c.memberId]!.add(c);
    }

    // Create list of members with unpaid bills
    final membersWithBills = memberBills.entries.map((e) {
      final bills = e.value;
      final totalAmount = bills.fold<double>(0, (sum, b) => sum + b.totalAmount);
      return {
        'memberId': e.key,
        'memberName': bills.first.memberName,
        'billCount': bills.length,
        'totalAmount': totalAmount,
      };
    }).toList();

    // Sort by name
    membersWithBills.sort((a, b) => (a['memberName'] as String).compareTo(b['memberName'] as String));

    final selectedMemberIds = <String>{};
    bool isLoading = false;
    bool selectAll = true;

    // Pre-select all
    for (final m in membersWithBills) {
      selectedMemberIds.add(m['memberId'] as String);
    }

    if (!mounted) return;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) {
          final currencyFormat = NumberFormat.currency(
            locale: 'id_ID',
            symbol: 'Rp',
            decimalDigits: 0,
          );
          final isDark = Theme.of(context).brightness == Brightness.dark;

          return Dialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
            elevation: 0,
            backgroundColor: Colors.transparent,
            child: Container(
              constraints: BoxConstraints(maxWidth: 400.w),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1A1A1A) : Colors.white,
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
                  // Premium Header
                  Container(
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.green.shade600, Colors.green.shade800],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.vertical(top: Radius.circular(28.r)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: Colors.white.withOpacity(0.2),
                                borderRadius: BorderRadius.circular(14.r),
                              ),
                              child: Icon(Icons.chat_rounded, color: Colors.white, size: 24.sp),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Pengingat WA',
                                    style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  Text(
                                    'Kirim tagihan iuran',
                                    style: TextStyle(
                                      color: Colors.white.withOpacity(0.8),
                                      fontSize: 11.sp,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (!isLoading)
                              IconButton(
                                icon: const Icon(Icons.close_rounded, color: Colors.white),
                                onPressed: () => Navigator.pop(context),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Selection Controls
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 8.h),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: Text(
                            'Pilih Anggota (${membersWithBills.length})',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white70 : Colors.grey[800],
                            ),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () {
                            setDialogState(() {
                              selectAll = !selectAll;
                              if (selectAll) {
                                for (final m in membersWithBills) {
                                  selectedMemberIds.add(m['memberId'] as String);
                                }
                              } else {
                                selectedMemberIds.clear();
                              }
                            });
                          },
                          icon: Icon(
                            selectAll ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded,
                            size: 18.sp,
                          ),
                          label: Text(selectAll ? 'Lepas Semua' : 'Pilih Semua'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.green.shade700,
                            padding: EdgeInsets.symmetric(horizontal: 8.w),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Member List
                  Flexible(
                    child: Container(
                      height: 300.h,
                      margin: EdgeInsets.symmetric(horizontal: 12.w),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.black26 : Colors.grey.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: ListView.separated(
                        shrinkWrap: true,
                        padding: EdgeInsets.all(8.w),
                        itemCount: membersWithBills.length,
                        separatorBuilder: (_, __) => SizedBox(height: 8.h),
                        itemBuilder: (context, index) {
                          final m = membersWithBills[index];
                          final memberId = m['memberId'] as String;
                          final isChecked = selectedMemberIds.contains(memberId);

                          return InkWell(
                            onTap: () {
                              setDialogState(() {
                                if (!isChecked) {
                                  selectedMemberIds.add(memberId);
                                } else {
                                  selectedMemberIds.remove(memberId);
                                }
                                selectAll = selectedMemberIds.length == membersWithBills.length;
                              });
                            },
                            borderRadius: BorderRadius.circular(16.r),
                            child: Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                color: isChecked 
                                  ? (isDark ? Colors.green.withOpacity(0.1) : Colors.green.shade50)
                                  : (isDark ? Colors.white.withOpacity(0.02) : Colors.white),
                                borderRadius: BorderRadius.circular(16.r),
                                border: Border.all(
                                  color: isChecked 
                                    ? Colors.green.withOpacity(0.3) 
                                    : (isDark ? Colors.white12 : Colors.grey.shade100),
                                ),
                              ),
                              child: Row(
                                children: [
                                  AnimatedContainer(
                                    duration: const Duration(milliseconds: 200),
                                    padding: EdgeInsets.all(2.w),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: isChecked ? Colors.green : Colors.transparent,
                                      border: Border.all(
                                        color: isChecked ? Colors.green : Colors.grey.shade400,
                                        width: 2,
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.check,
                                      size: 14.sp,
                                      color: isChecked ? Colors.white : Colors.transparent,
                                    ),
                                  ),
                                  SizedBox(width: 14.w),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          m['memberName'] as String,
                                          style: TextStyle(
                                            fontSize: 14.sp,
                                            fontWeight: FontWeight.bold,
                                            color: isDark ? Colors.white : Colors.grey[900],
                                          ),
                                        ),
                                        Text(
                                          '${m['billCount']} tagihan • ${currencyFormat.format(m['totalAmount'])}',
                                          style: TextStyle(
                                            fontSize: 11.sp,
                                            color: isDark ? Colors.grey[500] : Colors.grey[600],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),

                  // Actions
                  Padding(
                    padding: EdgeInsets.all(20.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextButton(
                            onPressed: isLoading ? null : () => Navigator.pop(context),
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
                              gradient: (isLoading || selectedMemberIds.isEmpty)
                                ? null
                                : LinearGradient(colors: [Colors.green.shade600, Colors.green.shade800]),
                              color: (isLoading || selectedMemberIds.isEmpty) ? Colors.grey[300] : null,
                              borderRadius: BorderRadius.circular(14.r),
                              boxShadow: (isLoading || selectedMemberIds.isEmpty)
                                ? []
                                : [
                                    BoxShadow(
                                      color: Colors.green.withOpacity(0.3),
                                      blurRadius: 8,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                            ),
                            child: ElevatedButton(
                              onPressed: isLoading || selectedMemberIds.isEmpty
                                  ? null
                                  : () async {
                                      setDialogState(() => isLoading = true);
                                      try {
                                        final functions = FirebaseFunctions.instanceFor(region: 'asia-southeast1');
                                        final callable = functions.httpsCallable('sendBillingReminder');
                                        final result = await callable.call({
                                          'tenantId': _tenantId,
                                          'memberIds': selectedMemberIds.toList(),
                                        });

                                        if (mounted) {
                                          Navigator.pop(context);
                                          ScaffoldMessenger.of(context).showSnackBar(
                                            SnackBar(
                                              content: Text(result.data['message'] ?? 'Pengingat terkirim'),
                                              backgroundColor: AppTheme.successColor,
                                              behavior: SnackBarBehavior.floating,
                                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                                            ),
                                          );
                                        }
                                      } catch (e) {
                                        setDialogState(() => isLoading = false);
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          SnackBar(content: Text('Gagal: $e')),
                                        );
                                      }
                                    },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: isLoading
                                  ? SizedBox(
                                      width: 20.w,
                                      height: 20.w,
                                      child: const CircularProgressIndicator(strokeWidth: 3, color: Colors.white),
                                    )
                                  : Text(
                                      'Kirim Pengingat (${selectedMemberIds.length})',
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
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}











class _ContributionCard extends StatelessWidget {

  final ContributionModel contribution;
  final VoidCallback? onConfirmPayment;
  final VoidCallback? onSubmitPayment;
  final bool isSelectionMode;
  final bool isSelected;
  final VoidCallback? onLongPress;
  final VoidCallback? onTap;
  final VoidCallback? onDownloadReceipt;
  final VoidCallback? onDelete;
  final VoidCallback? onRollback;
  final VoidCallback? onViewHistory;

  const _ContributionCard({
    required this.contribution,
    this.onConfirmPayment,
    this.onSubmitPayment,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onLongPress,
    this.onTap,
    this.onDownloadReceipt,
    this.onDelete,
    this.onRollback,
    this.onViewHistory,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor();
    final statusText = _getStatusText();
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? Colors.grey[900] : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 15,
            offset: const Offset(0, 5),
          ),
        ],
        border: isSelected 
            ? Border.all(color: Colors.blue.shade600, width: 2)
            : Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onLongPress: onLongPress,
            onTap: onTap,
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (isSelectionMode)
                        Padding(
                          padding: EdgeInsets.only(right: 12.w),
                          child: Icon(
                            isSelected ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                            color: isSelected ? Colors.blue.shade600 : Colors.grey,
                          ),
                        ),
                      
                      // Member Avatar
                      Container(
                        width: 48.w,
                        height: 48.w,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [Colors.blue.shade400, Colors.blue.shade700],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(16.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.blue.withOpacity(0.2),
                              blurRadius: 8,
                              offset: const Offset(0, 3),
                            ),
                          ],
                        ),
                        child: Center(
                          child: Text(
                            contribution.memberName.isNotEmpty
                                ? contribution.memberName[0].toUpperCase()
                                : '?',
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 18.sp,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 16.w),
                      
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              contribution.memberName,
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.grey[900],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              _formatPeriod(contribution.periodDate),
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: statusColor.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Text(
                              statusText,
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: statusColor,
                              ),
                            ),
                          ),
                          if (onDelete != null || onRollback != null || onViewHistory != null)
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'delete') onDelete?.call();
                                if (value == 'rollback') onRollback?.call();
                                if (value == 'history') onViewHistory?.call();
                              },
                              itemBuilder: (context) => [
                                if (onViewHistory != null)
                                  const PopupMenuItem(
                                    value: 'history',
                                    child: Row(
                                      children: [
                                        Icon(Icons.history_rounded, color: Colors.blue, size: 20),
                                        SizedBox(width: 8),
                                        Text('Riwayat'),
                                      ],
                                    ),
                                  ),
                                if (onDelete != null)
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20),
                                        SizedBox(width: 8),
                                        Text('Hapus Tagihan', style: TextStyle(color: Colors.red)),
                                      ],
                                    ),
                                  ),
                                if (onRollback != null)
                                  const PopupMenuItem(
                                    value: 'rollback',
                                    child: Row(
                                      children: [
                                        Icon(Icons.settings_backup_restore_rounded, color: Colors.orange, size: 20),
                                        SizedBox(width: 8),
                                        Text('Batalkan Verifikasi'),
                                      ],
                                    ),
                                  ),
                              ],
                              child: Padding(
                                padding: EdgeInsets.only(top: 8.h),
                                child: Icon(Icons.more_horiz_rounded, color: Colors.grey, size: 22.sp),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 16.h),
                  Divider(height: 1, color: Colors.grey.withOpacity(0.1)),
                  SizedBox(height: 16.h),
                  
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Rp ${_formatNumber(contribution.totalAmount)}',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.blue.shade300 : Colors.blue.shade700,
                            ),
                          ),

                          if (contribution.paidAt != null)
                            Text(
                              'Dibayar: ${_formatDate(contribution.paidAt!)}',
                              style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                            ),
                        ],
                      ),
                      
                      Wrap(
                        spacing: 8.w,
                        children: [
                          if (!contribution.isPaid && onConfirmPayment != null)
                            _CardActionButton(
                              icon: Icons.check_circle_rounded,
                              label: 'Verifikasi',
                              color: Colors.green.shade600,
                              onPressed: onConfirmPayment!,
                            ),
                          if (contribution.needsPayment && onSubmitPayment != null)
                            _CardActionButton(
                              icon: Icons.payment_rounded,
                              label: 'Bayar',
                              color: Colors.blue.shade600,
                              onPressed: onSubmitPayment!,
                            ),
                          if (contribution.isPaid && onDownloadReceipt != null)
                            _CardActionButton(
                              icon: Icons.receipt_long_rounded,
                              label: 'Kwitansi',
                              color: Colors.grey.shade600,
                              onPressed: onDownloadReceipt!,
                              isOutline: true,
                            ),
                        ],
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

  Color _getStatusColor() {
    switch (contribution.status) {
      case ContributionStatus.paid:
        return AppTheme.successColor;
      case ContributionStatus.pending:
        return Colors.orange;
      case ContributionStatus.submitted:
        return Colors.blue;
      case ContributionStatus.rejected:
        return Colors.red;
      case ContributionStatus.late:
        return Colors.red;
      case ContributionStatus.missed:
        return Colors.red.shade900;
    }
  }

  String _getStatusText() {
    switch (contribution.status) {
      case ContributionStatus.paid:
        return 'Lunas';
      case ContributionStatus.pending:
        return 'Belum Bayar';
      case ContributionStatus.submitted:
        return 'Menunggu Verifikasi';
      case ContributionStatus.rejected:
        return 'Ditolak';
      case ContributionStatus.late:
        return 'Terlambat';
      case ContributionStatus.missed:
        return 'Tidak Bayar';
    }
  }

  String _formatPeriod(DateTime date) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun',
      'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }

  String _formatNumber(double number) {
    return number.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }
}

class _CardActionButton extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onPressed;
  final bool isOutline;

  const _CardActionButton({
    required this.icon,
    required this.label,
    required this.color,
    required this.onPressed,
    this.isOutline = false,
  });

  @override
  Widget build(BuildContext context) {
    if (isOutline) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 16.sp),
        label: Text(label, style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold)),
        style: OutlinedButton.styleFrom(
          foregroundColor: color,
          side: BorderSide(color: color.withOpacity(0.5)),
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
        ),
      );
    }

    return ElevatedButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 16.sp),
      label: Text(label, style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold)),
      style: ElevatedButton.styleFrom(
        backgroundColor: color,
        foregroundColor: Colors.white,
        elevation: 0,
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
      ),
    );
  }
}

class _PaymentInfoRow extends StatefulWidget {
  final String label;
  final String value;
  final Color? color;
  final bool isBold;
  final bool copyable;
  final String? rawValue;

  const _PaymentInfoRow(this.label, this.value, {this.color, this.isBold = false, this.copyable = false, this.rawValue});

  @override
  State<_PaymentInfoRow> createState() => _PaymentInfoRowState();
}

class _PaymentInfoRowState extends State<_PaymentInfoRow> {
  bool _copied = false;

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: widget.rawValue ?? widget.value));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            widget.label,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: widget.isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          SizedBox(width: 8.w),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.value,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: widget.isBold ? FontWeight.bold : FontWeight.w500,
                      color: widget.color,
                    ),
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.copyable) ...[
                  SizedBox(width: 4.w),
                  InkWell(
                    onTap: _copied ? null : _copyToClipboard,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _copied
                          ? Icon(Icons.check, key: const ValueKey('check'), size: 16.sp, color: Colors.green)
                          : Icon(Icons.copy, key: const ValueKey('copy'), size: 16.sp, color: AppTheme.primaryColor),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _CopyButton extends StatefulWidget {
  final String value;
  final Color? color;
  const _CopyButton({required this.value, this.color});

  @override
  State<_CopyButton> createState() => _CopyButtonState();
}

class _CopyButtonState extends State<_CopyButton> {
  bool _copied = false;

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: widget.value));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: _copied ? null : _copyToClipboard,
      child: Container(
        padding: EdgeInsets.all(4.w),
        decoration: BoxDecoration(
          color: (widget.color ?? AppTheme.primaryColor).withOpacity(0.1),
          shape: BoxShape.circle,
        ),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: _copied
              ? Icon(Icons.check, key: const ValueKey('check'), size: 20.sp, color: Colors.green)
              : Icon(Icons.copy, key: const ValueKey('copy'), size: 20.sp, color: widget.color ?? AppTheme.primaryColor),
        ),
      ),
    );
}
}
class _BankInfoItem extends StatefulWidget {
  final String label;
  final String value;
  final bool copyable;

  const _BankInfoItem(this.label, this.value, {this.copyable = false});

  @override
  State<_BankInfoItem> createState() => _BankInfoItemState();
}

class _BankInfoItemState extends State<_BankInfoItem> {
  bool _copied = false;

  void _copyToClipboard() {
    Clipboard.setData(ClipboardData(text: widget.value));
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(widget.label, style: TextStyle(fontSize: 12.sp, color: isDark ? Colors.grey[400] : Colors.grey[600])),
          SizedBox(width: 8.w),
          Flexible(
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    widget.value,
                    style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w500, color: theme.colorScheme.onSurface),
                    textAlign: TextAlign.end,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (widget.copyable) ...[ 
                  SizedBox(width: 4.w),
                  InkWell(
                    onTap: _copied ? null : _copyToClipboard,
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: _copied
                          ? Icon(Icons.check, key: const ValueKey('check'), size: 16.sp, color: Colors.green)
                          : Icon(Icons.copy, key: const ValueKey('copy'), size: 16.sp, color: theme.colorScheme.primary),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
