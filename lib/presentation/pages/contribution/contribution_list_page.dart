import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/pdf_report_service.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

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
  RoleService? _roleService;
  late TabController _tabController;
  ContributionStatus? _filterStatus;
  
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
            _filterStatus = ContributionStatus.pending;
            break;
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

  Future<void> _loadTenantId() async {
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
      await _generateContributions(now.month, now.year);
    } catch (e) {
      debugPrint('Auto-generate: $e');
    }
  }

  Future<void> _exportPdf() async {
    if (_tenantId == null) return;
    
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

  @override
  Widget build(BuildContext context) {
    final isAdmin = _roleService?.isAdmin ?? false;
    final linkedMemberId = _roleService?.linkedMemberId;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAdmin ? 'Iuran Kas (Admin)' : 'Tagihan Saya'),
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(isAdmin ? 100.h : 48.h),
          child: Column(
            children: [
              if (isAdmin)
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'Cari nama anggota...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                            )
                          : null,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      filled: true,
                      fillColor: Colors.white,
                      contentPadding: EdgeInsets.symmetric(vertical: 0, horizontal: 12.w),
                    ),
                    onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                  ),
                ),
              TabBar(
                controller: _tabController,
                tabs: const [
                  Tab(text: 'Semua'),
                  Tab(text: 'Lunas'),
                  Tab(text: 'Belum'),
                ],
              ),
            ],
          ),
        ),
        actions: isAdmin ? [
          IconButton(
            icon: const Icon(Icons.add_box_outlined),
            tooltip: 'Input Manual/Advance',
            onPressed: () => _showManualEntryDialog(),
          ),
        ] : null,
      ),
      floatingActionButton: _isSelectionMode && _selectedIds.isNotEmpty
          ? FloatingActionButton.extended(
              onPressed: () {
                final selectedList = _selectedIds.toList();
                context.push('/submit-payment/bulk/$_tenantId', extra: selectedList);
              },
              label: Text('Bayar (${_selectedIds.length})'),
              icon: const Icon(Icons.payment),
            )
          : null,
      body: _tenantId == null
          ? const Center(child: CircularProgressIndicator())
          : StreamBuilder<List<ContributionModel>>(
              stream: _firestoreService.getContributionsStream(
                _tenantId!,
                status: _filterStatus,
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
                  padding: EdgeInsets.all(16.w),
                  itemCount: contributions.length,
                  itemBuilder: (context, index) {
                    final contrib = contributions[index];
                    final isSelected = _selectedIds.contains(contrib.id);
                    
                    return _ContributionCard(
                      contribution: contrib,
                      isSelectionMode: _isSelectionMode,
                      isSelected: isSelected,
                      onLongPress: () {
                        if (isAdmin || !contrib.needsPayment) return;
                        setState(() {
                          _isSelectionMode = true;
                          _selectedIds.add(contrib.id);
                        });
                      },
                      onTap: () {
                        if (_isSelectionMode) {
                          if (isAdmin || !contrib.needsPayment) return;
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
                      onConfirmPayment: isAdmin ? () => _showPaymentDialog(contrib) : null,
                      onSubmitPayment: !isAdmin && contrib.needsPayment && !_isSelectionMode
                          ? () => context.push('/submit-payment/${contrib.id}/$_tenantId')
                          : null,
                      onDownloadReceipt: contrib.isPaid
                          ? () => _pdfService.generateReceipt(
                                tenantName: _tenantName ?? 'Paguyuban',
                                contribution: contrib,
                              )
                          : null,
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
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
            'Tap tombol + untuk generate iuran bulan ini',
            style: TextStyle(fontSize: 14.sp, color: Colors.grey),
          ),
          SizedBox(height: 24.h),
          ElevatedButton.icon(
            onPressed: () => _showGenerateDialog(),
            icon: const Icon(Icons.add),
            label: const Text('Generate Iuran'),
          ),
        ],
      ),
    );
  }

  void _showGenerateDialog() {
    final now = DateTime.now();
    int selectedMonth = now.month;
    int selectedYear = now.year;
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Generate Iuran Bulanan'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                'Generate tagihan iuran untuk semua anggota aktif',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey),
              ),
              SizedBox(height: 16.h),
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
                        await _generateContributions(selectedMonth, selectedYear);
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Iuran berhasil digenerate')),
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
                  : const Text('Generate'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _generateContributions(int month, int year) async {
    final tenant = await _firestoreService.getTenant(_tenantId!);
    if (tenant == null) throw 'Tenant tidak ditemukan';

    final membersStream = _firestoreService.getMembersStream(_tenantId!);
    final members = await membersStream.first;
    
    final periodDate = DateTime(year, month, 1);
    final eligibleMembers = members.where((m) => 
      m.isActive && m.joinedAt.isBefore(periodDate)
    ).toList();

    if (eligibleMembers.isEmpty) throw 'Tidak ada anggota yang eligible untuk periode ini';

    final dueDay = tenant.config.contributionDueDay;
    final dueDate = DateTime(year, month, dueDay);

    final existingContributionsSnapshot = await _firestoreService.getContributionsStream(
      _tenantId!,
    ).first;

    final existingMemberIds = existingContributionsSnapshot
        .where((c) => 
          c.periodDate.year == year && 
          c.periodDate.month == month
        )
        .map((c) => c.memberId)
        .toSet();

    int generatedCount = 0;

    for (final member in eligibleMembers) {
      if (existingMemberIds.contains(member.id)) {
        continue;
      }

      final contribution = ContributionModel(
        id: '',
        memberId: member.id,
        memberName: member.name,
        tenantId: _tenantId!,
        amount: member.customContributionAmount ?? tenant.config.contributionAmount,
        periodDate: periodDate,
        dueDate: dueDate,
        status: ContributionStatus.pending,
      );
      await _firestoreService.createContribution(_tenantId!, contribution);
      generatedCount++;
    }
  }

  void _showPaymentDialog(ContributionModel contribution) {
    final notesController = TextEditingController();
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Konfirmasi Pembayaran'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _PaymentInfoRow('Anggota', contribution.memberName),
              _PaymentInfoRow('Periode', _formatPeriod(contribution.periodDate)),
              _PaymentInfoRow('Nominal', 'Rp ${_formatNumber(contribution.amount)}'),
              if (contribution.penaltyAmount != null && contribution.penaltyAmount! > 0)
                _PaymentInfoRow(
                  'Denda',
                  'Rp ${_formatNumber(contribution.penaltyAmount!)}',
                  color: Colors.red,
                ),
              Divider(height: 24.h),
              _PaymentInfoRow(
                'Total',
                'Rp ${_formatNumber(contribution.totalAmount)}',
                isBold: true,
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: notesController,
                decoration: const InputDecoration(
                  labelText: 'Catatan (opsional)',
                  border: OutlineInputBorder(),
                ),
                maxLines: 2,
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
                      setDialogState(() => isLoading = true);
                      try {
                        final updated = contribution.copyWith(
                          status: ContributionStatus.paid,
                          paidAt: DateTime.now(),
                          notes: notesController.text.trim().isNotEmpty
                              ? notesController.text.trim()
                              : null,
                        );
                        await _firestoreService.updateContribution(_tenantId!, updated);
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Pembayaran ${contribution.memberName} berhasil'),
                              backgroundColor: AppTheme.successColor,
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
              child: isLoading
                  ? SizedBox(
                      width: 20.w,
                      height: 20.w,
                      child: const CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Text('Konfirmasi Bayar'),
            ),
          ],
        ),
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
          return AlertDialog(
            title: const Text('Input Manual/Advance'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                   Text(
                    'Buat tagihan untuk periode tertentu (misal: bayar di muka)',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                  ),
                  SizedBox(height: 16.h),
                  StreamBuilder<List<MemberModel>>(
                    stream: _firestoreService.getMembersStream(_tenantId!),
                    builder: (context, snapshot) {
                      if (!snapshot.hasData) return const LinearProgressIndicator();
                      final members = snapshot.data!.where((m) => m.isActive).toList();
                      
                      return DropdownButtonFormField<MemberModel>(
                        value: selectedMember,
                        decoration: const InputDecoration(
                          labelText: 'Pilih Anggota',
                          border: OutlineInputBorder(),
                        ),
                        isExpanded: true,
                        items: members.map((m) {
                          return DropdownMenuItem(
                            value: m,
                            child: Text(m.name),
                          );
                        }).toList(),
                        onChanged: (v) => setDialogState(() => selectedMember = v),
                      );
                    },
                  ),
                  SizedBox(height: 12.h),
                  DropdownButtonFormField<int>(
                    value: startMonth,
                    decoration: const InputDecoration(
                      labelText: 'Mulai Bulan',
                      border: OutlineInputBorder(),
                    ),
                    items: List.generate(12, (i) => i + 1).map((m) {
                      return DropdownMenuItem(
                        value: m,
                        child: Text(_getMonthName(m)),
                      );
                    }).toList(),
                    onChanged: (v) => setDialogState(() => startMonth = v!),
                  ),
                  SizedBox(height: 12.h),
                  DropdownButtonFormField<int>(
                    value: startYear,
                    decoration: const InputDecoration(
                      labelText: 'Tahun',
                      border: OutlineInputBorder(),
                    ),
                    items: [now.year - 1, now.year, now.year + 1].map((y) {
                      return DropdownMenuItem(value: y, child: Text('$y'));
                    }).toList(),
                    onChanged: (v) => setDialogState(() => startYear = v!),
                  ),
                  SizedBox(height: 12.h),
                  TextFormField(
                    initialValue: duration.toString(),
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Durasi (Bulan)',
                      border: OutlineInputBorder(),
                      helperText: 'Contoh: 12 untuk 1 tahun',
                    ),
                    onChanged: (v) => duration = int.tryParse(v) ?? 1,
                  ),
                  SizedBox(height: 12.h),
                  SwitchListTile(
                    title: const Text('Langsung Lunas'),
                    subtitle: const Text('Tandai sebagai sudah dibayar'),
                    value: isPaid,
                    onChanged: (v) => setDialogState(() => isPaid = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(context),
                child: const Text('Batal'),
              ),
              ElevatedButton(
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
                child: isLoading
                    ? SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Proses'),
              ),
            ],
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
      );

      await _firestoreService.createContribution(_tenantId!, contribution);
      createdCount++;
    }

    if (createdCount == 0 && skippedCount > 0) {
      throw 'Semua periode yang dipilih sudah ada tagihannya.';
    }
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

  const _ContributionCard({
    required this.contribution,
    this.onConfirmPayment,
    this.onSubmitPayment,
    this.isSelectionMode = false,
    this.isSelected = false,
    this.onLongPress,
    this.onTap,
    this.onDownloadReceipt,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = _getStatusColor();
    final statusText = _getStatusText();

    return Card(
      margin: EdgeInsets.only(bottom: 10.h),
      shape: isSelected 
          ? RoundedRectangleBorder(
              side: BorderSide(color: AppTheme.primaryColor, width: 2),
              borderRadius: BorderRadius.circular(12.r),
            )
          : null,
      clipBehavior: Clip.antiAlias,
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
                        isSelected ? Icons.check_box : Icons.check_box_outline_blank,
                        color: isSelected ? AppTheme.primaryColor : Colors.grey,
                      ),
                    ),
                  CircleAvatar(
                    radius: 20.r,
                    backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                    child: Text(
                      contribution.memberName.isNotEmpty
                          ? contribution.memberName[0].toUpperCase()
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
                          contribution.memberName,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          _formatPeriod(contribution.periodDate),
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      statusText,
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: statusColor,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 12.h),
              Divider(height: 1),
              SizedBox(height: 12.h),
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
                          color: AppTheme.primaryColor,
                        ),
                      ),
                      if (contribution.paidAt != null)
                        Text(
                          'Dibayar: ${_formatDate(contribution.paidAt!)}',
                          style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                        ),
                    ],
                  ),
                  if (!contribution.isPaid && onConfirmPayment != null)
                    ElevatedButton.icon(
                      onPressed: onConfirmPayment,
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('Konfirmasi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.successColor,
                        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      ),
                    ),
                  if (contribution.needsPayment && onSubmitPayment != null)
                    ElevatedButton.icon(
                      onPressed: onSubmitPayment,
                      icon: const Icon(Icons.upload, size: 18),
                      label: const Text('Bayar'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      ),
                    ),
                  if (contribution.isPaid && onDownloadReceipt != null)
                    OutlinedButton.icon(
                      onPressed: onDownloadReceipt,
                      icon: const Icon(Icons.receipt_long, size: 18),
                      label: const Text('Kwitansi'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppTheme.primaryColor,
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                      ),
                    ),
                ],
              ),
            ],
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

class _PaymentInfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? color;
  final bool isBold;

  const _PaymentInfoRow(this.label, this.value, {this.color, this.isBold = false});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
