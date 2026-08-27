import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';

class PdfReportService {
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');

  // Generate Contribution Report
  Future<void> generateContributionReport({
    required String tenantName,
    required List<ContributionModel> contributions,
    required DateTime periodStart,
    required DateTime periodEnd,
  }) async {
    final pdf = pw.Document();

    final paidContributions = contributions.where((c) => c.status == ContributionStatus.paid).toList();
    final unpaidContributions = contributions.where((c) => c.status != ContributionStatus.paid).toList();
    
    final totalPaid = paidContributions.fold<double>(0, (sum, c) => sum + c.totalAmount);
    final totalUnpaid = unpaidContributions.fold<double>(0, (sum, c) => sum + c.totalAmount);

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => _buildHeader(tenantName, 'Laporan Iuran Kas'),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          // Period Info
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Periode: ${dateFormat.format(periodStart)} - ${dateFormat.format(periodEnd)}'),
                pw.Text('Dicetak: ${dateFormat.format(DateTime.now())}'),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Summary Cards
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: _buildSummaryBox('Total Lunas', currencyFormat.format(totalPaid), PdfColors.green)),
              pw.SizedBox(width: 10),
              pw.Expanded(child: _buildSummaryBox('Total Tunggakan', currencyFormat.format(totalUnpaid), PdfColors.red)),
              pw.SizedBox(width: 10),
              pw.Expanded(child: _buildSummaryBox('Jumlah Transaksi', '${paidContributions.length} lunas', PdfColors.blue)),
            ],
          ),
          pw.SizedBox(height: 20),

          // Paid Contributions Table
          pw.Text('Pembayaran Lunas', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
          pw.SizedBox(height: 8),
          if (paidContributions.isNotEmpty)
            _buildContributionTable(paidContributions, headerColor: PdfColors.green800)
          else
            pw.Text('Tidak ada pembayaran', style: const pw.TextStyle(color: PdfColors.grey)),
          
          pw.SizedBox(height: 20),

          // Unpaid Contributions
          pw.Text('Tunggakan', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
          pw.SizedBox(height: 8),
          if (unpaidContributions.isNotEmpty)
            _buildContributionTable(unpaidContributions, headerColor: PdfColors.orange800)
          else
            pw.Text('Tidak ada tunggakan', style: const pw.TextStyle(color: PdfColors.grey)),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  // Generate Member List Report
  Future<void> generateMemberReport({
    required String tenantName,
    required List<MemberModel> members,
  }) async {
    final pdf = pw.Document();

    final activeMembers = members.where((m) => m.isActive).toList();
    final inactiveMembers = members.where((m) => !m.isActive).toList();

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => _buildHeader(tenantName, 'Daftar Anggota'),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          // Summary
          pw.Row(
            children: [
              pw.Expanded(child: _buildSummaryBox('Total Anggota', '${members.length}', PdfColors.blue)),
              pw.SizedBox(width: 10),
              pw.Expanded(child: _buildSummaryBox('Aktif', '${activeMembers.length}', PdfColors.green)),
              pw.SizedBox(width: 10),
              pw.Expanded(child: _buildSummaryBox('Non-Aktif', '${inactiveMembers.length}', PdfColors.grey)),
            ],
          ),
          pw.SizedBox(height: 20),

          // Member Table
          pw.TableHelper.fromTextArray(
            headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
            headerDecoration: const pw.BoxDecoration(color: PdfColors.blueGrey800),
            cellPadding: const pw.EdgeInsets.all(8),
            cellAlignments: {
              0: pw.Alignment.centerLeft,
              1: pw.Alignment.centerLeft,
              2: pw.Alignment.center,
              3: pw.Alignment.center,
            },
            headers: ['No', 'Nama', 'Telepon', 'Status'],
            data: members.asMap().entries.map((entry) {
              final i = entry.key;
              final m = entry.value;
              return [
                '${i + 1}',
                m.name,
                m.phone ?? '-',
                m.isActive ? 'Aktif' : 'Non-Aktif',
              ];
            }).toList(),
          ),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  pw.Widget _buildHeader(String tenantName, String reportTitle) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 20),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(tenantName, style: pw.TextStyle(fontSize: 20, fontWeight: pw.FontWeight.bold)),
          pw.SizedBox(height: 4),
          pw.Text(reportTitle, style: const pw.TextStyle(fontSize: 16, color: PdfColors.grey700)),
          pw.Divider(thickness: 2),
        ],
      ),
    );
  }

  pw.Widget _buildFooter(pw.Context context) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text('Microfintech - Paguyuban Kas', style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey)),
          pw.Text('Halaman ${context.pageNumber} dari ${context.pagesCount}', style: const pw.TextStyle(fontSize: 10)),
        ],
      ),
    );
  }

  pw.Widget _buildSummaryBox(String title, String value, PdfColor color) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(12),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: color, width: 2),
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(title, style: pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.SizedBox(height: 4),
          pw.Text(value, style: pw.TextStyle(fontSize: 14, fontWeight: pw.FontWeight.bold, color: color)),
        ],
      ),
    );
  }

  // Generate Financial Report (Income & Expense)
  Future<void> generateFinancialReport({
    required String tenantName,
    required List<ContributionModel> contributions,
    required List<TransactionModel> transactions,
    required DateTime periodStart,
    required DateTime periodEnd,
  }) async {
    final pdf = pw.Document();

    // Normalize dates for inclusive filtering (Start 00:00:00 to End 23:59:59)
    final effectiveStart = DateTime(periodStart.year, periodStart.month, periodStart.day);
    final effectiveEnd = DateTime(periodEnd.year, periodEnd.month, periodEnd.day, 23, 59, 59);

    // 1. Calculate Initial Balance (Saldo Awal)
    // Manual Income before period
    final prevManualContribIncome = contributions
        .where((c) => c.status == ContributionStatus.paid && 
                      c.paidAt != null && 
                      c.paidAt!.isBefore(effectiveStart) &&
                      c.paymentMethod == PaymentMethod.manual)
        .fold<double>(0, (sum, c) => sum + c.totalAmount);

    final prevManualDepositIncome = transactions
        .where((t) => t.type == TransactionType.deposit && 
                      t.createdAt.isBefore(effectiveStart) &&
                      t.paymentMethod == PaymentMethod.manual)
        .fold<double>(0, (sum, t) => sum + t.amount);
        
    final prevManualIncome = prevManualContribIncome + prevManualDepositIncome;

    // Virtual Income before period
    final prevVirtualContribIncome = contributions
        .where((c) => c.status == ContributionStatus.paid && 
                      c.paidAt != null && 
                      c.paidAt!.isBefore(effectiveStart) &&
                      c.paymentMethod == PaymentMethod.midtrans)
        .fold<double>(0, (sum, c) => sum + c.totalAmount);

    final prevVirtualDepositIncome = transactions
        .where((t) => t.type == TransactionType.deposit && 
                      t.createdAt.isBefore(effectiveStart) &&
                      t.paymentMethod == PaymentMethod.midtrans)
        .fold<double>(0, (sum, t) => sum + t.amount);
        
    final prevVirtualIncome = prevVirtualContribIncome + prevVirtualDepositIncome;

    // Manual Expense before period
    final prevManualExpense = transactions
        .where((t) => t.type == TransactionType.expense && 
                      t.createdAt.isBefore(effectiveStart) &&
                      t.paymentMethod == PaymentMethod.manual)
        .fold<double>(0, (sum, t) => sum + t.amount);
        
    // Virtual Expense before period (usually 0, but for completeness)
    final prevVirtualExpense = transactions
        .where((t) => t.type == TransactionType.expense && 
                      t.createdAt.isBefore(effectiveStart) &&
                      t.paymentMethod == PaymentMethod.midtrans)
        .fold<double>(0, (sum, t) => sum + t.amount);
        
    final initialManualBalance = prevManualIncome - prevManualExpense;
    final initialVirtualBalance = prevVirtualIncome - prevVirtualExpense;
    final initialBalance = initialManualBalance + initialVirtualBalance;

    // 2. Calculate Current Period Income (Contributions + Deposits)
    final currentPaidContributions = contributions.where((c) => 
        c.status == ContributionStatus.paid && 
        c.paidAt != null && 
        !c.paidAt!.isBefore(effectiveStart) && 
        !c.paidAt!.isAfter(effectiveEnd)
    ).toList();
    
    final currentManualIncome = currentPaidContributions
        .where((c) => c.paymentMethod == PaymentMethod.manual)
        .fold<double>(0, (sum, c) => sum + c.totalAmount);
    
    final currentVirtualIncome = currentPaidContributions
        .where((c) => c.paymentMethod == PaymentMethod.midtrans)
        .fold<double>(0, (sum, c) => sum + c.totalAmount);

    final currentDeposits = transactions.where((t) => 
        t.type == TransactionType.deposit && 
        !t.createdAt.isBefore(effectiveStart) && 
        !t.createdAt.isAfter(effectiveEnd)
    ).toList();

    final currentManualDepositIncome = currentDeposits
        .where((t) => t.paymentMethod == PaymentMethod.manual)
        .fold<double>(0, (sum, t) => sum + t.amount);
        
    final currentVirtualDepositIncome = currentDeposits
        .where((t) => t.paymentMethod == PaymentMethod.midtrans)
        .fold<double>(0, (sum, t) => sum + t.amount);
    
    final totalCurrentManualIncome = currentManualIncome + currentManualDepositIncome;
    final totalCurrentVirtualIncome = currentVirtualIncome + currentVirtualDepositIncome;
    final currentIncome = totalCurrentManualIncome + totalCurrentVirtualIncome;

    // 3. Calculate Current Period Expenses
    final currentExpenses = transactions.where((t) => 
        t.type == TransactionType.expense && 
        !t.createdAt.isBefore(effectiveStart) && 
        !t.createdAt.isAfter(effectiveEnd)
    ).toList();
    
    final currentExpense = currentExpenses.fold<double>(0, (sum, t) => sum + t.amount);

    // 4. Calculate Unpaid (Tunggakan) - This is mostly current/outstanding status, regardless of time? 
    // Usually reports display outstanding tunggakan as of report date. 
    // Converting to: Tunggakan for THIS period or All time? 
    // User context: "tunggakan tetap ditampilkan". Let's keep it as ALL outstanding or filtered by period?
    // Usually "Tunggakan" means "Debt that exists NOW". 
    // But if it's a monthly report, maybe "Tunggakan bulan ini"?
    // Existing logic was "All Unpaid". Let's keep "All Unpaid" for now as it's safer for "Reminder".
    print('PDF DEBUG: Total contributions: ${contributions.length}');
    final unpaidContributions = contributions.where((c) => c.status != ContributionStatus.paid).toList();
    print('PDF DEBUG: Unpaid contributions: ${unpaidContributions.length}');
    final totalUnpaid = unpaidContributions.fold<double>(0, (sum, c) => sum + c.totalAmount);

    // 5. Final Balance
    final finalBalance = initialBalance + currentIncome - currentExpense;

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        header: (context) => _buildHeader(tenantName, 'Laporan Keuangan Bulanan'),
        footer: (context) => _buildFooter(context),
        build: (context) => [
          // Period Info
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColors.grey100,
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text('Periode: ${dateFormat.format(periodStart)} - ${dateFormat.format(periodEnd)}'),
                pw.Text('Dicetak: ${dateFormat.format(DateTime.now())}'),
              ],
            ),
          ),
          pw.SizedBox(height: 20),

          // Summary Cards
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(child: _buildSummaryBox('Saldo Awal', currencyFormat.format(initialBalance), PdfColors.grey700)),
              pw.SizedBox(width: 8),
              pw.Expanded(child: _buildSummaryBox('Pemasukan', currencyFormat.format(currentIncome), PdfColors.green)),
              pw.SizedBox(width: 8),
              pw.Expanded(child: _buildSummaryBox('Pengeluaran', currencyFormat.format(currentExpense), PdfColors.red)),
              pw.SizedBox(width: 8),
              pw.Expanded(child: _buildSummaryBox('Saldo Akhir', currencyFormat.format(finalBalance), PdfColors.blue)),
            ],
          ),
          pw.SizedBox(height: 10),
          // Tunggakan separate row or small text? Let's keep it visible but maybe distinct
          pw.Row(children: [
             pw.Expanded(child: _buildSummaryBox('Total Tunggakan (Outstanding)', currencyFormat.format(totalUnpaid), PdfColors.orange)),
          ]),
          
          pw.SizedBox(height: 20),

          // Income Section
          pw.Text('Rincian Pemasukan (Iuran)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
          pw.SizedBox(height: 8),
          if (currentPaidContributions.isNotEmpty)
            _buildContributionTable(currentPaidContributions, headerColor: PdfColors.green800)
          else
            pw.Text('Tidak ada pemasukan iuran periode ini', style: const pw.TextStyle(color: PdfColors.grey)),
          
          pw.SizedBox(height: 20),

          // Deposit Section
          if (currentDeposits.isNotEmpty) ...[
            pw.Text('Rincian Pemasukan Lainnya', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
            pw.SizedBox(height: 8),
            _buildExpenseTable(currentDeposits, headerColor: PdfColors.green800), // Re-using expense table format (Date, Desc, Amount)
            pw.SizedBox(height: 20),
          ],

          // Expense Section
          pw.Text('Rincian Pengeluaran', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
          pw.SizedBox(height: 8),
          if (currentExpenses.isNotEmpty)
            _buildExpenseTable(currentExpenses)
          else
            pw.Text('Tidak ada pengeluaran periode ini', style: const pw.TextStyle(color: PdfColors.grey)),

          pw.SizedBox(height: 20),

          // Unpaid Section
          pw.Text('Daftar Tunggakan (Outstanding)', style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 14)),
          pw.SizedBox(height: 8),
          if (unpaidContributions.isNotEmpty)
            _buildContributionTable(unpaidContributions, headerColor: PdfColors.orange800) 
          else
            pw.Text('Tidak ada tunggakan', style: const pw.TextStyle(color: PdfColors.grey)),
        ],
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  pw.Widget _buildExpenseTable(List<TransactionModel> expenses, {PdfColor headerColor = PdfColors.red800}) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: headerColor),
      cellPadding: const pw.EdgeInsets.all(6),
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.centerLeft,
        2: pw.Alignment.centerRight,
      },
      headers: ['Tanggal', 'Keterangan', 'Jumlah'],
      data: expenses.map((t) => [
        dateFormat.format(t.createdAt),
        t.description ?? 'Pengeluaran Operasional',
        currencyFormat.format(t.amount),
      ]).toList(),
    );
  }

  pw.Widget _buildContributionTable(List<ContributionModel> contributions, {PdfColor headerColor = PdfColors.blueGrey800}) {
    return pw.TableHelper.fromTextArray(
      headerStyle: pw.TextStyle(fontWeight: pw.FontWeight.bold, color: PdfColors.white),
      headerDecoration: pw.BoxDecoration(color: headerColor),
      cellPadding: const pw.EdgeInsets.all(6),
      cellAlignments: {
        0: pw.Alignment.centerLeft,
        1: pw.Alignment.center,
        2: pw.Alignment.centerRight,
        3: pw.Alignment.centerRight,
        4: pw.Alignment.centerLeft,
        5: pw.Alignment.center,
      },
      headers: ['Nama', 'Periode', 'Tgl Bayar', 'Nominal', 'Metode', 'Status'],
      data: contributions.map((c) => [
        c.memberName,
        dateFormat.format(c.periodDate),
        c.paidAt != null ? dateFormat.format(c.paidAt!) : '-',
        currencyFormat.format(c.totalAmount),
        _formatPaymentMethod(c.paymentMethod),
        c.status == ContributionStatus.paid ? 'Lunas' : 'Belum',
      ]).toList(),
    );
  }
  // Generate Single Receipt
  Future<void> generateReceipt({
    required String tenantName,
    required ContributionModel contribution,
  }) async {
    final pdf = pw.Document();

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a6, // Small receipt size
        margin: const pw.EdgeInsets.all(20),
        build: (context) {
          return pw.Container(
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey300),
              borderRadius: pw.BorderRadius.circular(10),
            ),
            padding: const pw.EdgeInsets.all(16),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.center,
              children: [
                // Header
                pw.Text(tenantName, style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16)),
                pw.SizedBox(height: 4),
                pw.Text('Kwitansi Pembayaran', style: const pw.TextStyle(fontSize: 12, color: PdfColors.grey700)),
                pw.Divider(),
                pw.SizedBox(height: 10),

                // Details
                _buildReceiptRow('No. Transaksi', '#${contribution.uniqueCode}'),
                _buildReceiptRow('Tanggal Bayar', contribution.paidAt != null ? dateFormat.format(contribution.paidAt!) : '-'),
                _buildReceiptRow('Metode Bayar', _formatPaymentMethod(contribution.paymentMethod)),
                _buildReceiptRow('Diterima Dari', contribution.memberName),
                pw.SizedBox(height: 10),
                pw.Divider(borderStyle: pw.BorderStyle.dashed),
                pw.SizedBox(height: 10),

                // Amount Section
                _buildReceiptRow('Iuran Periode', dateFormat.format(contribution.periodDate)),
                pw.SizedBox(height: 8),
                pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: [
                    pw.Text('Total Bayar', style: pw.TextStyle(fontWeight: pw.FontWeight.bold)),
                    pw.Text(currencyFormat.format(contribution.totalAmount), style: pw.TextStyle(fontWeight: pw.FontWeight.bold, fontSize: 16)),
                  ],
                ),
                
                // Note if any
                if (contribution.notes != null && contribution.notes!.isNotEmpty) ...[
                   pw.SizedBox(height: 10),
                   pw.Text('Catatan: ${contribution.notes}', style: pw.TextStyle(fontSize: 10, color: PdfColors.grey, fontStyle: pw.FontStyle.italic)),
                ],

                pw.Spacer(),
                
                // Footer / Validated
                pw.Container(
                  padding: const pw.EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: pw.BoxDecoration(
                    border: pw.Border.all(color: PdfColors.green),
                    borderRadius: pw.BorderRadius.circular(4),
                  ),
                  child: pw.Text('LUNAS / VERIFIED', style: pw.TextStyle(color: PdfColors.green, fontWeight: pw.FontWeight.bold, fontSize: 10)),
                ),
                pw.SizedBox(height: 8),
                pw.Text('Terima kasih atas pembayaran Anda', style: const pw.TextStyle(fontSize: 8, color: PdfColors.grey)),
              ],
            ),
          );
        },
      ),
    );

    await Printing.layoutPdf(onLayout: (format) async => pdf.save());
  }

  pw.Widget _buildReceiptRow(String label, String value) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: const pw.TextStyle(fontSize: 10, color: PdfColors.grey700)),
          pw.Text(value, style: pw.TextStyle(fontSize: 10, fontWeight: pw.FontWeight.bold)),
        ],
      ),
    );
  }

  String _formatPaymentMethod(PaymentMethod method) {
    switch (method) {
      case PaymentMethod.midtrans:
        return 'Otomatis';
      case PaymentMethod.manual:
      default:
        return 'Manual';
    }
  }
}
