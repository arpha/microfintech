import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/pdf_report_service.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_input_dialog.dart';
import 'package:microfintech/presentation/pages/transaction/transaction_detail_dialog.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TransactionListPage extends StatefulWidget {
  const TransactionListPage({super.key});

  @override
  State<TransactionListPage> createState() => _TransactionListPageState();
}

class _TransactionListPageState extends State<TransactionListPage> {
  final _firestoreService = FirestoreService();
  final _pdfService = PdfReportService();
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
    _loadTenantId();
  }

  Future<void> _loadTenantId() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final tenantId = await _firestoreService.getUserTenantId(uid);
      if (tenantId != null) {
        final tenant = await _firestoreService.getTenant(tenantId);
        if (mounted) {
          setState(() {
            _tenantId = tenantId;
            _tenantName = tenant?.name ?? 'Paguyuban';
          });
          
          final user = await _firestoreService.getCurrentUser(tenantId, uid);
          if (mounted) setState(() => _currentUser = user);
        }
      }
    }
  }

  Future<void> _exportPdf() async {
    if (_tenantId == null) return;
    
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Menyiapkan laporan keuangan...')),
    );
    
    final contributions = await _firestoreService
        .getContributionsStream(_tenantId!)
        .first;
    
    final transactions = await _firestoreService
        .getTransactionsStream(_tenantId!, limit: 1000)
        .first;
    
    // Period for report header (defaults to current month)
    final now = DateTime.now();
    final periodStart = DateTime(now.year, now.month, 1);
    final periodEnd = DateTime(now.year, now.month + 1, 0);
    
    await _pdfService.generateFinancialReport(
      tenantName: _tenantName ?? 'Paguyuban',
      contributions: contributions,
      transactions: transactions,
      periodStart: periodStart,
      periodEnd: periodEnd,
    );
  }
  
  String _getMonthName(int month) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return months[month - 1];
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Transaksi'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            onPressed: _exportPdf,
            tooltip: 'Export Laporan Keuangan',
          ),
        ],
      ),
      body: Column(
        children: [
          // Month/Year Filter Row
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _selectedMonth,
                    decoration: InputDecoration(
                      labelText: 'Bulan',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    ),
                    items: List.generate(12, (i) => i + 1).map((m) {
                      return DropdownMenuItem(value: m, child: Text(_getMonthName(m)));
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedMonth = v!),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    value: _selectedYear,
                    decoration: InputDecoration(
                      labelText: 'Tahun',
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
                      contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    ),
                    items: [DateTime.now().year - 1, DateTime.now().year, DateTime.now().year + 1].map((y) {
                      return DropdownMenuItem(value: y, child: Text('$y'));
                    }).toList(),
                    onChanged: (v) => setState(() => _selectedYear = v!),
                  ),
                ),
              ],
            ),
          ),
          
          // Filter Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            child: Row(
              children: [
                _FilterChip(
                  label: 'Semua',
                  isSelected: _selectedFilter == 'all',
                  onTap: () => setState(() => _selectedFilter = 'all'),
                ),
                SizedBox(width: 8.w),
                _FilterChip(
                  label: 'Iuran',
                  isSelected: _selectedFilter == 'contribution',
                  onTap: () => setState(() => _selectedFilter = 'contribution'),
                ),
                SizedBox(width: 8.w),
                _FilterChip(
                  label: 'Arisan',
                  isSelected: _selectedFilter == 'arisan',
                  onTap: () => setState(() => _selectedFilter = 'arisan'),
                ),
                SizedBox(width: 8.w),
                _FilterChip(
                  label: 'Pengeluaran',
                  isSelected: _selectedFilter == 'expense',
                  onTap: () => setState(() => _selectedFilter = 'expense'),
                ),
              ],
            ),
          ),
          
          // Transaction List
          Expanded(
            child: _buildTransactionList(),
          ),
        ],
      ),
      floatingActionButton: _currentUser?.isAdmin == true
          ? FloatingActionButton.extended(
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
              icon: const Icon(Icons.add),
              label: const Text('Catat Transaksi'),
              backgroundColor: AppTheme.primaryColor,
            )
          : null,
    );
  }

  Widget _buildTransactionList() {
    if (_selectedFilter == 'arisan') {
      return _buildArisanList();
    } else if (_selectedFilter == 'contribution') {
      return _buildContributionList();
    } else if (_selectedFilter == 'expense') {
      return _buildExpenseList();
    } else {
      // All - show both
      return _buildAllTransactions();
    }
  }

  Widget _buildAllTransactions() {
    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!, status: ContributionStatus.paid),
      builder: (context, contribSnapshot) {
        return StreamBuilder<List<ArisanModel>>(
          stream: _firestoreService.getArisanStream(_tenantId!),
          builder: (context, arisanSnapshot) {
             return StreamBuilder<List<TransactionModel>>(
              stream: _firestoreService.getTransactionsStream(_tenantId!, limit: 100),
              builder: (context, txSnapshot) {
                if (contribSnapshot.connectionState == ConnectionState.waiting ||
                    arisanSnapshot.connectionState == ConnectionState.waiting ||
                    txSnapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final contributions = contribSnapshot.data ?? [];
                final arisanList = arisanSnapshot.data ?? [];
                final transactions = txSnapshot.data ?? [];

                // Build combined list
                List<Map<String, dynamic>> combinedList = [];

                // Add contributions
                for (var c in contributions) {
                  combinedList.add({
                    'name': c.memberName,
                    'type': 'contribution',
                    'amount': c.totalAmount,
                    'date': c.paidAt ?? c.periodDate,
                    'details': 'Iuran ${DateFormat('MMMM yyyy', 'id_ID').format(c.periodDate)}',
                  });
                }

                // Add arisan wins
                for (var arisan in arisanList) {
                  for (var round in arisan.rounds) {
                    combinedList.add({
                      'name': round.winnerName,
                      'type': 'arisan_win',
                      'amount': arisan.totalPot,
                      'date': round.drawDate,
                    });
                  }
                }

                // Add expenses from transactions
                for (var tx in transactions) {
                  if (tx.type == TransactionType.expense) {
                    combinedList.add({
                      'name': 'Pengeluaran Kas',
                      'type': 'expense',
                      'amount': tx.amount,
                      'date': tx.createdAt,
                      'description': tx.description,
                      'proofUrl': tx.proofUrl,
                    });
                  } else if (tx.type == TransactionType.deposit) {
                    combinedList.add({
                      'name': 'Pemasukan Lainnya',
                      'type': 'deposit',
                      'amount': tx.amount,
                      'date': tx.createdAt,
                      'description': tx.description,
                      'proofUrl': tx.proofUrl,
                    });
                  }
                }

                // Sort by date
                combinedList.sort((a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));
                
                // Filter by selected month/year
                combinedList = combinedList.where((tx) {
                  final date = tx['date'] as DateTime;
                  return date.year == _selectedYear && date.month == _selectedMonth;
                }).toList();
                
                // Inject Ads
                if (combinedList.isNotEmpty) {
                  final List<Map<String, dynamic>> withAds = [];
                  for (int i = 0; i < combinedList.length; i++) {
                    withAds.add(combinedList[i]);
                    if ((i + 1) % 6 == 0) {
                      withAds.add({'type': 'ad'});
                    }
                  }
                  combinedList = withAds;
                }
                
                if (combinedList.isEmpty) {
                  return const Center(
                    child: Text('Belum ada transaksi', style: TextStyle(color: Colors.grey)),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.all(16.w),
                  itemCount: combinedList.length,
                  itemBuilder: (context, index) => _buildTransactionTile(combinedList[index]),
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildContributionList() {
    return StreamBuilder<List<ContributionModel>>(
      stream: _firestoreService.getContributionsStream(_tenantId!, status: ContributionStatus.paid),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final contributions = snapshot.data ?? [];

        if (contributions.isEmpty) {
          return Center(
            child: Text('Belum ada iuran yang lunas', style: TextStyle(color: Colors.grey)),
          );
        }

        return ListView.builder(
          padding: EdgeInsets.all(16.w),
          itemCount: contributions.length,
          itemBuilder: (context, index) {
            final c = contributions[index];
            return _buildTransactionTile({
              'name': c.memberName,
              'type': 'contribution',
              'amount': c.totalAmount,
              'date': c.paidAt ?? c.periodDate,
            });
          },
        );
      },
    );
  }

  Widget _buildArisanList() {
    return StreamBuilder<List<ArisanModel>>(
      stream: _firestoreService.getArisanStream(_tenantId!),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final arisanList = snapshot.data ?? [];
        List<Map<String, dynamic>> transactions = [];

        for (var arisan in arisanList) {
          for (var round in arisan.rounds) {
            transactions.add({
              'name': round.winnerName,
              'type': 'arisan_win',
              'amount': arisan.totalPot,
              'date': round.drawDate,
              'arisanName': arisan.name,
            });
          }
        }

        transactions.sort((a, b) => (b['date'] as DateTime).compareTo(a['date'] as DateTime));

        if (transactions.isEmpty) {
          return Center(
            child: Text('Belum ada undian arisan', style: TextStyle(color: Colors.grey)),
          );
        }

        return ListView.builder(
          padding: EdgeInsets.all(16.w),
          itemCount: transactions.length,
          itemBuilder: (context, index) => _buildTransactionTile(transactions[index]),
        );
      },
    );
  }

  Widget _buildExpenseList() {
    return StreamBuilder<List<TransactionModel>>(
      stream: _firestoreService.getTransactionsStream(_tenantId!, limit: 100),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        final transactions = snapshot.data ?? [];
        final expenses = transactions.where((tx) => tx.type == TransactionType.expense).toList();

        if (expenses.isEmpty) {
          return Center(
            child: Text('Belum ada pengeluaran', style: TextStyle(color: Colors.grey)),
          );
        }

        return ListView.builder(
          padding: EdgeInsets.all(16.w),
          itemCount: expenses.length,
          itemBuilder: (context, index) {
            final tx = expenses[index];
            return _buildTransactionTile({
              'name': 'Pengeluaran Kas',
              'type': 'expense',
              'amount': tx.amount,
              'date': tx.createdAt,
              'description': tx.description,
              'proofUrl': tx.proofUrl,
            });
          },
        );
      },
    );
  }

  Widget _buildTransactionTile(Map<String, dynamic> tx) {
    if (tx['type'] == 'ad') {
       return const Padding(
         padding: EdgeInsets.only(bottom: 12.0),
         child: NativeAdWidget(),
       );
    }
    
    final type = tx['type'] as String;
    final amount = tx['amount'] as double;
    final date = tx['date'] as DateTime;
    final description = tx['description'] as String?;
    final proofUrl = tx['proofUrl'] as String?;

    String typeLabel;
    IconData typeIcon;
    Color typeColor;
    bool isCredit = true;

    switch (type) {
      case 'contribution':
        typeLabel = 'Iuran Kas';
        typeIcon = Icons.payments;
        typeColor = AppTheme.successColor;
        break;
      case 'arisan_win':
        typeLabel = 'Menang Arisan';
        typeIcon = Icons.emoji_events;
        typeColor = Colors.amber;
        isCredit = false;
        break;
      case 'expense':
        typeLabel = 'Pengeluaran';
        typeIcon = Icons.outbox;
        typeColor = Colors.red;
        isCredit = false;
        break;
      case 'deposit':
        typeLabel = 'Pemasukan';
        typeIcon = Icons.savings;
        typeColor = AppTheme.successColor;
        isCredit = true;
        break;
      default:
        typeLabel = 'Lainnya';
        typeIcon = Icons.receipt;
        typeColor = Colors.grey;
    }

    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: typeColor.withValues(alpha: 0.1),
          child: Icon(typeIcon, color: typeColor),
        ),
        title: Text(
          description ?? tx['name'] as String,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(description ?? tx['details'] as String? ?? typeLabel),
            Text(
              dateFormat.format(date),
              style: TextStyle(fontSize: 11.sp, color: Colors.grey),
            ),
          ],
        ),
        trailing: Text(
          '${isCredit ? '+' : '-'}${currencyFormat.format(amount)}',
          style: TextStyle(
            color: isCredit ? AppTheme.successColor : Colors.red,
            fontWeight: FontWeight.w600,
            fontSize: 14.sp,
          ),
        ),
        isThreeLine: true,
        onTap: () {
          showDialog(
            context: context,
            builder: (context) => TransactionDetailDialog(transaction: tx),
          );
        },
      ),
    );
  }

  // Method removed as it's replaced by TransactionDetailDialog
}

class _FilterChip extends StatelessWidget {
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  const _FilterChip({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryColor
              : AppTheme.primaryColor.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : AppTheme.primaryColor,
            fontWeight: FontWeight.w500,
            fontSize: 13.sp,
          ),
        ),
      ),
    );
  }
}
