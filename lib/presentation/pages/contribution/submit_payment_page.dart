import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/contribution_model.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:intl/intl.dart';

class SubmitPaymentPage extends StatefulWidget {
  final List<String> contributionIds;
  final String tenantId;

  const SubmitPaymentPage({
    super.key,
    required this.contributionIds,
    required this.tenantId,
  });

  @override
  State<SubmitPaymentPage> createState() => _SubmitPaymentPageState();
}

class _SubmitPaymentPageState extends State<SubmitPaymentPage> {
  final _firestoreService = FirestoreService();
  final _imagePicker = ImagePicker();
  final currencyFormat = NumberFormat.currency(
    locale: 'id_ID',
    symbol: 'Rp ',
    decimalDigits: 0,
  );

  List<ContributionModel> _contributions = [];
  TenantModel? _tenant;
  XFile? _proofImage;
  Uint8List? _imageBytes;
  bool _isLoading = true;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final tenant = await _firestoreService.getTenant(widget.tenantId);
      
      // Assign unique code when member opens payment page (if not already assigned)
      await _firestoreService.assignUniqueCodeForPayment(
        widget.tenantId,
        widget.contributionIds,
      );
      
      // Re-fetch contributions with the assigned unique code
      final futures = widget.contributionIds.map((id) => 
        _firestoreService.getContribution(widget.tenantId, id)
      );
      
      final results = await Future.wait(futures);
      final contributions = results.whereType<ContributionModel>().toList();

      if (mounted) {
        setState(() {
          _contributions = contributions;
          _tenant = tenant;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) {
         setState(() => _isLoading = false);
         ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text('Error loading data: $e')),
         );
      }
    }
  }


  Future<void> _pickImage() async {
    final picked = await _imagePicker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 70,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _proofImage = picked;
        _imageBytes = bytes;
      });
    }
  }

  Future<void> _takePhoto() async {
    if (kIsWeb) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Kamera tidak tersedia di Web. Gunakan Galeri.')),
      );
      return;
    }
    
    final picked = await _imagePicker.pickImage(
      source: ImageSource.camera,
      imageQuality: 70,
    );
    if (picked != null) {
      final bytes = await picked.readAsBytes();
      setState(() {
        _proofImage = picked;
        _imageBytes = bytes;
      });
    }
  }

  Future<void> _submitPayment() async {
    if (_proofImage == null || _imageBytes == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pilih bukti transfer terlebih dahulu')),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = '${widget.contributionIds.first}_bulk_$timestamp.jpg';
      final storageRef = FirebaseStorage.instance
          .ref()
          .child('payment_proofs')
          .child(widget.tenantId)
          .child(fileName);

      await storageRef.putData(
        _imageBytes!,
        SettableMetadata(contentType: 'image/jpeg'),
      );
      final downloadUrl = await storageRef.getDownloadURL();

      if (widget.contributionIds.length > 1) {
        await _firestoreService.submitBulkPayment(
          widget.tenantId,
          widget.contributionIds,
          downloadUrl,
        );
      } else {
        await _firestoreService.submitPayment(
          widget.tenantId,
          widget.contributionIds.first,
          downloadUrl,
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bukti pembayaran berhasil dikirim. Menunggu verifikasi admin.'),
            backgroundColor: AppTheme.successColor,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Submit Pembayaran')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    if (_contributions.isEmpty || _tenant == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Submit Pembayaran')),
        body: const Center(child: Text('Data tidak ditemukan')),
      );
    }

    final config = _tenant!.config;
    final hasBankInfo = config.bankName != null && 
        config.bankAccountNo != null && 
        config.bankAccountName != null;

    final totalAmount = _contributions.fold<double>(0, (sum, c) => sum + c.totalAmount);
    final isBulk = _contributions.length > 1;
    // All contributions share the same unique code (assigned when page opened)
    final uniqueCode = _contributions.first.uniqueCode;
    final paymentAmount = totalAmount + uniqueCode;

    return Scaffold(
      appBar: AppBar(title: const Text('Submit Pembayaran')),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Card(
              child: Padding(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Detail Pembayaran',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    if (isBulk) ...[
                      Text('${_contributions.length} Tagihan Dipilih:', 
                           style: TextStyle(fontWeight: FontWeight.w500)),
                      SizedBox(height: 8.h),
                      ..._contributions.map((c) => Padding(
                        padding: EdgeInsets.only(left: 8.w, bottom: 4.h),
                        child: Text('- ${_formatPeriod(c.periodDate)}: ${currencyFormat.format(c.totalAmount)}'),
                      )),
                      Divider(),
                    ] else
                      _InfoRow('Periode', _formatPeriod(_contributions.first.periodDate)),
                    
                    _InfoRow('Total Nominal', currencyFormat.format(totalAmount)),
                    
                    if (uniqueCode > 0) ...[
                      _InfoRow('Kode Unik', '+$uniqueCode'),
                      Divider(height: 16.h),
                      _InfoRow(
                        'TOTAL TRANSFER',
                        currencyFormat.format(paymentAmount),
                        isBold: true,
                        color: AppTheme.primaryColor,
                      ),
                    ],
                  ],
                ),
              ),
            ),
            SizedBox(height: 16.h),

            if (hasBankInfo)
              Card(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                child: Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.account_balance, color: AppTheme.primaryColor),
                          SizedBox(width: 8.w),
                          Text(
                            'Transfer ke Rekening',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12.h),
                      _InfoRow('Bank', config.bankName!),
                      _InfoRow('No. Rekening', config.bankAccountNo!),
                      _InfoRow('Atas Nama', config.bankAccountName!),
                    ],
                  ),
                ),
              )
            else
              Card(
                color: Colors.orange.withValues(alpha: 0.1),
                child: Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Row(
                    children: [
                      Icon(Icons.warning, color: Colors.orange),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          'Informasi rekening belum diatur. Hubungi admin.',
                          style: TextStyle(color: Colors.orange[800]),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            SizedBox(height: 24.h),

            if (uniqueCode > 0)
              Card(
                color: Colors.blue.withValues(alpha: 0.1),
                child: Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Row(
                    children: [
                      Icon(Icons.info, color: Colors.blue),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          'Kode unik (+$uniqueCode) memudahkan admin melacak pembayaran Anda di mutasi rekening.',
                          style: TextStyle(color: Colors.blue[800], fontSize: 13.sp),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            SizedBox(height: 24.h),

            Text(
              'Upload Bukti Transfer',
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 12.h),

            if (_imageBytes != null)
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12.r),
                    child: Image.memory(
                      _imageBytes!,
                      width: double.infinity,
                      height: 200.h,
                      fit: BoxFit.cover,
                    ),
                  ),
                  Positioned(
                    top: 8,
                    right: 8,
                    child: IconButton.filled(
                      onPressed: () => setState(() {
                        _proofImage = null;
                        _imageBytes = null;
                      }),
                      icon: const Icon(Icons.close),
                      style: IconButton.styleFrom(backgroundColor: Colors.red),
                    ),
                  ),
                ],
              )
            else
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _pickImage,
                      icon: const Icon(Icons.photo_library),
                      label: const Text('Galeri'),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                      ),
                    ),
                  ),
                  if (!kIsWeb) ...[
                    SizedBox(width: 12.w),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _takePhoto,
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Kamera'),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            SizedBox(height: 32.h),

            if (_contributions.any((c) => c.isRejected && c.rejectReason != null)) ...[
              Card(
                color: Colors.red.withValues(alpha: 0.1),
                child: Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    children: _contributions
                        .where((c) => c.isRejected && c.rejectReason != null)
                        .map((c) => Padding(
                          padding: EdgeInsets.only(bottom: 8.h),
                          child: Row(
                            children: [
                              Icon(Icons.error, color: Colors.red, size: 16),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: Text(
                                  '${_formatPeriod(c.periodDate)}: ${c.rejectReason}',
                                  style: TextStyle(color: Colors.red[800], fontSize: 13.sp),
                                ),
                              ),
                            ],
                          ),
                        )).toList(),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
            ],

            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: (_isSubmitting || !hasBankInfo || _proofImage == null) 
                    ? null 
                    : _submitPayment,
                style: ElevatedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  backgroundColor: AppTheme.primaryColor,
                ),
                child: _isSubmitting
                    ? SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text(
                        'Kirim Bukti Pembayaran',
                        style: TextStyle(fontSize: 16, color: Colors.white),
                      ),
              ),
            ),
            SizedBox(height: 48.h),
          ],
        ),
      ),
    );
  }

  String _formatPeriod(DateTime date) {
    const months = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];
    return '${months[date.month - 1]} ${date.year}';
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final bool isBold;
  final Color? color;

  const _InfoRow(this.label, this.value, {this.isBold = false, this.color});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(color: Colors.grey[600])),
          Text(
            value,
            style: TextStyle(
              fontWeight: isBold ? FontWeight.bold : FontWeight.w500,
              color: color,
              fontSize: isBold ? 16.sp : 14.sp,
            ),
          ),
        ],
      ),
    );
  }
}
