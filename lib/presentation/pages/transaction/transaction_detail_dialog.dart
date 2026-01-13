import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:intl/intl.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';

class TransactionDetailDialog extends StatelessWidget {
  final Map<String, dynamic> transaction;

  const TransactionDetailDialog({super.key, required this.transaction});

  @override
  Widget build(BuildContext context) {
    final type = transaction['type'] as String;
    final amount = transaction['amount'] as double;
    final date = transaction['date'] as DateTime;
    final description = transaction['description'] as String?;
    final proofUrl = transaction['proofUrl'] as String?;
    final name = transaction['name'] as String;
    
    final currencyFormat = NumberFormat.currency(
      locale: 'id_ID',
      symbol: 'Rp ',
      decimalDigits: 0,
    );
    final dateFormat = DateFormat('EEEE, dd MMMM yyyy HH:mm', 'id_ID');

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Header
            Container(
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: Column(
                children: [
                  Text(
                    'Detail Transaksi',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 10.h),
                  Text(
                    currencyFormat.format(amount),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 32.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
            
            Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildDetailRow('Tanggal', dateFormat.format(date)),
                  _buildDetailRow('Tipe', _getTypeLabel(type)),
                  _buildDetailRow('Nama', name),
                  if (description != null && description.isNotEmpty)
                    _buildDetailRow('Keterangan', description),
                    
                  SizedBox(height: 20.h),
                  
                  if (proofUrl != null) ...[
                    OutlinedButton.icon(
                      onPressed: () => _showProofImage(context, proofUrl),
                      icon: const Icon(Icons.receipt),
                      label: const Text('Lihat Bukti Foto'),
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(double.infinity, 50),
                      ),
                    ),
                    SizedBox(height: 20.h),
                  ],
                  
                  // ADVERTISEMENT
                  const Divider(),
                  const Center(child: Text('Sponsored', style: TextStyle(color: Colors.grey, fontSize: 10))),
                  const NativeAdWidget(),
                  
                  SizedBox(height: 10.h),
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Tutup'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 100.w,
            child: Text(
              label,
              style: TextStyle(color: Colors.grey, fontSize: 14.sp),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getTypeLabel(String type) {
    switch (type) {
      case 'contribution': return 'Iuran Kas';
      case 'arisan_win': return 'Menang Arisan';
      case 'expense': return 'Pengeluaran';
      case 'deposit': return 'Pemasukan';
      default: return 'Lainnya';
    }
  }

  void _showProofImage(BuildContext context, String url) {
    showDialog(
      context: context,
      builder: (_) => Dialog(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CachedNetworkImage(
              imageUrl: url,
              placeholder: (_, __) => const CircularProgressIndicator(),
              errorWidget: (_, __, ___) => const Icon(Icons.error),
            ),
            TextButton(
              onPressed: () => Navigator.pop(context), // Close image dialog, NOT the detail dialog
              child: const Text('Tutup'),
            ),
          ],
        ),
      ),
    );
  }
}
