import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/transaction_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/storage_service.dart';
import 'package:uuid/uuid.dart';
import 'dart:io' as io;
import 'package:microfintech/services/ad_service.dart';
import 'package:microfintech/presentation/pages/transaction/camera_capture_page.dart';

class TransactionInputDialog extends StatefulWidget {
  final String tenantId;
  final String userId;
  final TransactionType? initialType;
  final XFile? recoveryFile;

  const TransactionInputDialog({
    super.key, 
    required this.tenantId, 
    required this.userId, 
    this.initialType,
    this.recoveryFile,
  });

  @override
  State<TransactionInputDialog> createState() => _TransactionInputDialogState();
}

class _TransactionInputDialogState extends State<TransactionInputDialog> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _descController = TextEditingController();
  final _picker = ImagePicker();
  
  late TransactionType _type;
  DateTime _selectedDate = DateTime.now();
  XFile? _imageFile;
  bool _isUploading = false;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType ?? TransactionType.expense;
    if (widget.recoveryFile != null) {
      _imageFile = widget.recoveryFile;
    }
    _retrieveLostData();
  }

  Future<void> _retrieveLostData() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) {
      return;
    }
    if (response.file != null) {
      if (mounted) {
        setState(() {
          _imageFile = response.file;
        });
      }
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descController.dispose();
    super.dispose();
  }

  Future<void> _pickImage(ImageSource source) async {
    try {
      XFile? picked;
      
      if (source == ImageSource.camera) {
        // Use in-app camera to prevent background death
        picked = await Navigator.push<XFile>(
          context,
          MaterialPageRoute(builder: (context) => const CameraCapturePage()),
        );
      } else {
        // Use picker for gallery (usually safe)
        picked = await _picker.pickImage(
          source: source, 
          imageQuality: 70,
          maxWidth: 800,
          maxHeight: 800,
        );
      }

      if (picked != null) {
        if (mounted) {
          setState(() {
            _imageFile = picked;
          });
        }
      }
    } catch (e) {
      debugPrint('Error picking image: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengambil foto: $e')),
        );
      }
    }
  }

  void _showImageSourcePicker() {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24.r))),
      backgroundColor: Theme.of(context).cardColor,
      builder: (context) => Padding(
        padding: EdgeInsets.all(24.w),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2.r)),
            ),
            SizedBox(height: 24.h),
            Text(
              'Pilih Sumber Foto',
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 24.h),
            Row(
              children: [
                Expanded(
                  child: _buildSourceOption(
                    icon: Icons.camera_alt_rounded,
                    label: 'Kamera',
                    color: Colors.blue,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.camera);
                    },
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: _buildSourceOption(
                    icon: Icons.photo_library_rounded,
                    label: 'Galeri',
                    color: Colors.purple,
                    onTap: () {
                      Navigator.pop(context);
                      _pickImage(ImageSource.gallery);
                    },
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceOption({required IconData icon, required String label, required Color color, required VoidCallback onTap}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 24.h),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 40.sp, color: color),
            SizedBox(height: 12.h),
            Text(label, style: TextStyle(color: color, fontWeight: FontWeight.bold)),
          ],
        ),
      ),
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    
    setState(() => _isUploading = true);

    try {
      String? proofUrl;

      if (_imageFile != null) {
        final fileName = 'transaction_${const Uuid().v4()}.jpg';
        final destination = 'tenants/${widget.tenantId}/private/proofs/$fileName';
        proofUrl = await StorageService().uploadFile(
          destination: destination,
          xFile: _imageFile,
          metadata: {'uploaderId': widget.userId},
        );
      }

      final transaction = TransactionModel(
        id: '',
        tenantId: widget.tenantId,
        type: _type,
        amount: double.parse(_amountController.text.replaceAll(RegExp(r'[^0-9]'), '')),
        description: _descController.text,
        proofUrl: proofUrl,
        createdAt: _selectedDate,
        createdBy: widget.userId,
      );

      await FirestoreService().createTransaction(widget.tenantId, transaction);

    // Show Interstitial Ad upon successful transaction save
    await AdService.instance.showInterstitialAd();

    if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                const Icon(Icons.check_circle_rounded, color: Colors.white),
                SizedBox(width: 12.w),
                Expanded(child: Text(proofUrl != null ? 'Transaksi & Bukti Tersimpan!' : 'Transaksi Tersimpan!')),
              ],
            ),
            backgroundColor: AppTheme.successColor,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
            margin: EdgeInsets.all(16.w),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isExpense = _type == TransactionType.expense;
    
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
      elevation: 0,
      backgroundColor: Colors.transparent,
      child: Container(
        decoration: BoxDecoration(
          color: Theme.of(context).cardColor,
          borderRadius: BorderRadius.circular(24.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.2),
              blurRadius: 24,
              offset: const Offset(0, 12),
            ),
          ],
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: EdgeInsets.symmetric(vertical: 24.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isExpense 
                      ? [Colors.red.shade700, Colors.orange.shade700] 
                      : [AppTheme.primaryColor, AppTheme.secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                ),
                child: Center(
                  child: Text(
                    'Catat Transaksi',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.5,
                    ),
                  ),
                ),
              ),

              Padding(
                padding: EdgeInsets.all(24.w),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Type Switcher
                      Container(
                        padding: EdgeInsets.all(4.w),
                        decoration: BoxDecoration(
                          color: Colors.grey.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(16.r),
                        ),
                        child: Row(
                          children: [
                            Expanded(child: _buildTypeButton('Pengeluaran', TransactionType.expense)),
                            Expanded(child: _buildTypeButton('Pemasukan', TransactionType.deposit)),
                          ],
                        ),
                      ),
                      SizedBox(height: 24.h),

                      // Inputs
                      _buildLabel(context, 'Nominal'),
                      TextFormField(
                        controller: _amountController,
                        style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87),
                        keyboardType: TextInputType.number,
                        decoration: _inputDecoration(context, hint: '0', prefix: 'Rp '),
                        validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 16.h),

                      _buildLabel(context, 'Keterangan'),
                      TextFormField(
                        controller: _descController,
                        maxLines: 2,
                        style: TextStyle(color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87),
                        decoration: _inputDecoration(context, hint: 'Contoh: Beli sapu, Uang kas...'),
                        validator: (v) => v!.isEmpty ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 16.h),

                      _buildLabel(context, 'Tanggal'),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                            builder: (context, child) {
                              return Theme(
                                data: Theme.of(context).copyWith(
                                  colorScheme: ColorScheme.fromSeed(
                                    seedColor: AppTheme.primaryColor,
                                    brightness: Theme.of(context).brightness,
                                  ).copyWith(
                                    primary: AppTheme.primaryColor,
                                    onPrimary: Colors.white,
                                  ),
                                ),
                                child: child!,
                              );
                            },
                          );
                          if (picked != null) setState(() => _selectedDate = picked);
                        },
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.withOpacity(0.3)),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, color: Colors.grey[600], size: 20.sp),
                              SizedBox(width: 12.w),
                              Text(
                                '${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}',
                                style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500, color: Theme.of(context).brightness == Brightness.dark ? Colors.white : Colors.black87),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: 24.h),

                      // Image Upload
                      _buildLabel(context, 'Bukti Foto (Opsional)'),
                      InkWell(
                        onTap: _showImageSourcePicker,
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          height: 160.h,
                          decoration: BoxDecoration(
                            color: Colors.grey.withOpacity(0.05),
                            border: Border.all(
                              color: _imageFile != null ? AppTheme.primaryColor : Colors.grey.withOpacity(0.3),
                              width: _imageFile != null ? 2 : 1,
                              style: _imageFile != null ? BorderStyle.solid : BorderStyle.solid, // Dashed unsupported natively easily without package
                            ),
                            borderRadius: BorderRadius.circular(12.r),
                            image: _imageFile != null
                                ? DecorationImage(
                                    image: kIsWeb 
                                        ? NetworkImage(_imageFile!.path) as ImageProvider
                                        : FileImage(io.File(_imageFile!.path)), 
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: _imageFile == null
                              ? Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(Icons.cloud_upload_rounded, color: Colors.grey[400], size: 48.sp),
                                    SizedBox(height: 8.h),
                                    Text('Tap untuk upload bukti', style: TextStyle(color: Colors.grey[600], fontSize: 12.sp)),
                                  ],
                                )
                              : null,
                        ),
                      ),
                      if (_imageFile != null)
                        Center(
                          child: TextButton.icon(
                            onPressed: _showImageSourcePicker,
                            icon: const Icon(Icons.refresh_rounded, size: 16),
                            label: const Text('Ganti Foto'),
                            style: TextButton.styleFrom(foregroundColor: Colors.red),
                          ),
                        ),
                      SizedBox(height: 32.h),

                      // Action Buttons
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: _isUploading ? null : () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 16.h),
                                side: BorderSide(color: Colors.grey.withOpacity(0.3)),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                              ),
                              child: Text(
                                'Batal', 
                                style: TextStyle(
                                  color: Colors.grey[600],
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.sp,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: Container(
                              decoration: BoxDecoration(
                                gradient: _isUploading 
                                  ? null 
                                  : LinearGradient(
                                      colors: isExpense 
                                        ? [Colors.red.shade600, Colors.red.shade800] 
                                        : [AppTheme.successColor, Colors.teal.shade700],
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                    ),
                                color: _isUploading ? Colors.grey[300] : null,
                                borderRadius: BorderRadius.circular(14.r),
                                boxShadow: _isUploading ? [] : [
                                  BoxShadow(
                                    color: (isExpense ? Colors.red : AppTheme.successColor).withOpacity(0.3),
                                    blurRadius: 10,
                                    offset: const Offset(0, 4),
                                  ),
                                ],
                              ),
                              child: ElevatedButton(
                                onPressed: _isUploading ? null : _submit,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  shadowColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  padding: EdgeInsets.symmetric(vertical: 16.h),
                                  elevation: 0,
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                                ),
                                child: _isUploading
                                    ? SizedBox(
                                        width: 20.w, 
                                        height: 20.w, 
                                        child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5)
                                      )
                                    : Text(
                                        'Simpan Transaksi', 
                                        style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 13.sp,
                                          letterSpacing: 0.2,
                                        ),
                                        maxLines: 1,
                                        overflow: TextOverflow.visible,
                                        softWrap: false,
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLabel(BuildContext context, String text) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Text(
        text, 
        style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold, color: isDark ? Colors.grey[400] : Colors.grey[700]),
      ),
    );
  }

  InputDecoration _inputDecoration(BuildContext context, {required String hint, String? prefix}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return InputDecoration(
      hintText: hint,
      prefixText: prefix,
      filled: true,
      hintStyle: TextStyle(color: isDark ? Colors.grey[600] : Colors.grey[400]),
      prefixStyle: TextStyle(color: isDark ? Colors.white : Colors.black87),
      fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.05),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12.r),
        borderSide: const BorderSide(color: AppTheme.primaryColor),
      ),
    );
  }

  Widget _buildTypeButton(String label, TransactionType type) {
    final isSelected = _type == type;
    final color = type == TransactionType.expense ? Colors.red : AppTheme.successColor;
    
    return GestureDetector(
      onTap: () => setState(() => _type = type),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          color: isSelected ? Colors.white : Colors.transparent,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: isSelected ? [BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 4, offset: const Offset(0, 2))] : null,
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? color : Colors.grey,
            fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
          ),
        ),
      ),
    );
  }
}
