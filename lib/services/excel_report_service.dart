import 'package:excel/excel.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/services/export/export_helper.dart';

class ExcelReportService {
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  final dateFormat = DateFormat('dd/MM/yyyy', 'id_ID');

  Future<void> generateFinancialReport({
    required String tenantName,
    required List<ContributionModel> contributions,
    required List<TransactionModel> transactions,
    required DateTime periodStart,
    required DateTime periodEnd,
  }) async {
    final excel = Excel.createExcel();
    
    // Rename default Sheet1 to "Ringkasan"
    const summarySheetName = 'Ringkasan';
    excel.rename('Sheet1', summarySheetName);
    
    // Calculate Summaries
    final paidContributions = contributions.where((c) => c.status == ContributionStatus.paid).toList();
    final unpaidContributions = contributions.where((c) => c.status != ContributionStatus.paid).toList();
    
    // Current Period Filter
    final currentPaid = paidContributions.where((c) => 
      c.paidAt != null && 
      !c.paidAt!.isBefore(periodStart) && 
      !c.paidAt!.isAfter(periodEnd)
    ).toList();
    
    final currentDeposits = transactions.where((t) => 
      t.type == TransactionType.deposit && 
      !t.createdAt.isBefore(periodStart) && 
      !t.createdAt.isAfter(periodEnd)
    ).toList();

    final currentExpenses = transactions.where((t) => 
      t.type == TransactionType.expense && 
      !t.createdAt.isBefore(periodStart) && 
      !t.createdAt.isAfter(periodEnd)
    ).toList();

    final totalIncome = currentPaid.fold<double>(0, (sum, c) => sum + c.totalAmount) +
                        currentDeposits.fold<double>(0, (sum, t) => sum + t.amount);
    
    final totalExpense = currentExpenses.fold<double>(0, (sum, t) => sum + t.amount);
    
    // ============ SHEET 1: RINGKASAN ============
    final summarySheet = excel[summarySheetName];
    
    // Styling
    final headerStyle = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.blueGrey800,
      horizontalAlign: HorizontalAlign.Center,
    );

    // Title
    summarySheet.cell(CellIndex.indexByString('A1')).value = TextCellValue(tenantName);
    summarySheet.cell(CellIndex.indexByString('A1')).cellStyle = CellStyle(bold: true, fontSize: 16);
    
    summarySheet.cell(CellIndex.indexByString('A2')).value = TextCellValue('Laporan Keuangan: ${dateFormat.format(periodStart)} - ${dateFormat.format(periodEnd)}');
    
    // Summary Table
    summarySheet.cell(CellIndex.indexByString('A4')).value = TextCellValue('Kategori');
    summarySheet.cell(CellIndex.indexByString('B4')).value = TextCellValue('Jumlah');
    
    summarySheet.cell(CellIndex.indexByString('A4')).cellStyle = headerStyle;
    summarySheet.cell(CellIndex.indexByString('B4')).cellStyle = headerStyle;

    summarySheet.cell(CellIndex.indexByString('A5')).value = TextCellValue('Pemasukan Iuran');
    summarySheet.cell(CellIndex.indexByString('B5')).value = DoubleCellValue(currentPaid.fold(0, (sum, c) => sum + c.totalAmount));
    
    summarySheet.cell(CellIndex.indexByString('A6')).value = TextCellValue('Pemasukan Lainnya');
    summarySheet.cell(CellIndex.indexByString('B6')).value = DoubleCellValue(currentDeposits.fold(0, (sum, t) => sum + t.amount));
    
    summarySheet.cell(CellIndex.indexByString('A7')).value = TextCellValue('Pengeluaran');
    summarySheet.cell(CellIndex.indexByString('B7')).value = DoubleCellValue(totalExpense);
    
    summarySheet.cell(CellIndex.indexByString('A8')).value = TextCellValue('Surplus/Defisit');
    summarySheet.cell(CellIndex.indexByString('B8')).value = DoubleCellValue(totalIncome - totalExpense);

    // ============ SHEET 2: RINCIAN PEMASUKAN ============
    final incomeSheet = excel['Pemasukan'];
    
    // Headers (Green)
    final greenHeader = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.green800, 
      horizontalAlign: HorizontalAlign.Center,
    );
    
    final headersIncome = ['Tanggal', 'Nama', 'Keterangan', 'Nominal', 'Status'];
    for (var i = 0; i < headersIncome.length; i++) {
        final cell = incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = TextCellValue(headersIncome[i]);
        cell.cellStyle = greenHeader;
    }

    var rowIdx = 1;
    
    // Add Iuran
    for (var c in currentPaid) {
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx)).value = TextCellValue(dateFormat.format(c.paidAt ?? c.periodDate));
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIdx)).value = TextCellValue(c.memberName);
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIdx)).value = TextCellValue('Iuran ${dateFormat.format(c.periodDate)}');
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIdx)).value = DoubleCellValue(c.totalAmount);
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIdx)).value = TextCellValue('Lunas');
      rowIdx++;
    }
    
    // Add Deposits
    for (var t in currentDeposits) {
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx)).value = TextCellValue(dateFormat.format(t.createdAt));
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIdx)).value = TextCellValue('Pemasukan Lain');
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIdx)).value = TextCellValue(t.description ?? '-');
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIdx)).value = DoubleCellValue(t.amount);
      incomeSheet.cell(CellIndex.indexByColumnRow(columnIndex: 4, rowIndex: rowIdx)).value = TextCellValue('Selesai');
      rowIdx++;
    }
    
    // ============ SHEET 3: PENGELUARAN ============
    final expenseSheet = excel['Pengeluaran'];
    final redHeader = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.red800,
      horizontalAlign: HorizontalAlign.Center,
    );
    
    final headersExpense = ['Tanggal', 'Keterangan', 'Nominal'];
    for (var i = 0; i < headersExpense.length; i++) {
        final cell = expenseSheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = TextCellValue(headersExpense[i]);
        cell.cellStyle = redHeader;
    }
    
    rowIdx = 1;
    for (var t in currentExpenses) {
      expenseSheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx)).value = TextCellValue(dateFormat.format(t.createdAt));
      expenseSheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIdx)).value = TextCellValue(t.description ?? '-');
      expenseSheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIdx)).value = DoubleCellValue(t.amount);
      rowIdx++;
    }
    
    // ============ SHEET 4: TUNGGAKAN ============
    final unpaidSheet = excel['Tunggakan'];
    final orangeHeader = CellStyle(
      bold: true,
      fontColorHex: ExcelColor.white,
      backgroundColorHex: ExcelColor.orange800, 
      horizontalAlign: HorizontalAlign.Center,
    );
    
    final headersUnpaid = ['Nama', 'Bulan/Periode', 'Nominal', 'Status'];
    for (var i = 0; i < headersUnpaid.length; i++) {
        final cell = unpaidSheet.cell(CellIndex.indexByColumnRow(columnIndex: i, rowIndex: 0));
        cell.value = TextCellValue(headersUnpaid[i]);
        cell.cellStyle = orangeHeader;
    }
    
    rowIdx = 1;
    for (var c in unpaidContributions) {
      unpaidSheet.cell(CellIndex.indexByColumnRow(columnIndex: 0, rowIndex: rowIdx)).value = TextCellValue(c.memberName);
      unpaidSheet.cell(CellIndex.indexByColumnRow(columnIndex: 1, rowIndex: rowIdx)).value = TextCellValue(dateFormat.format(c.periodDate));
      unpaidSheet.cell(CellIndex.indexByColumnRow(columnIndex: 2, rowIndex: rowIdx)).value = DoubleCellValue(c.totalAmount);
      unpaidSheet.cell(CellIndex.indexByColumnRow(columnIndex: 3, rowIndex: rowIdx)).value = TextCellValue('Belum Bayar');
      rowIdx++;
    }

    // Save
    final fileName = 'Laporan_${tenantName.replaceAll(' ', '_')}_${DateFormat('yyyyMM').format(periodStart)}.xlsx';
    final fileBytes = excel.save();
    
    if (fileBytes != null) {
      await saveAndLaunchFile(fileBytes, fileName);
    }
  }
}
