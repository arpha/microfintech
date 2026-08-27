import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:microfintech/app/theme.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'dart:io' as io;
import 'package:flutter/services.dart';
import 'dart:ui' as ui;
import 'package:microfintech/services/export/export_helper.dart';

class TenantQrDialog extends StatefulWidget {
  final String tenantId;
  final String tenantName;

  const TenantQrDialog({
    super.key, 
    required this.tenantId,
    required this.tenantName,
  });

  @override
  State<TenantQrDialog> createState() => _TenantQrDialogState();
}

class _TenantQrDialogState extends State<TenantQrDialog> {
  final GlobalKey _qrKey = GlobalKey();
  bool _isSaving = false;

  Future<Uint8List?> _captureQrBytes() async {
    try {
      RenderRepaintBoundary boundary = _qrKey.currentContext!.findRenderObject() as RenderRepaintBoundary;
      ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData!.buffer.asUint8List();
    } catch (e) {
      debugPrint('Error capturing QR: $e');
      return null;
    }
  }

  Future<io.File?> _captureQrImage() async {
    final bytes = await _captureQrBytes();
    if (bytes == null) return null;
    
    try {
      final tempDir = await getTemporaryDirectory();
      final file = io.File('${tempDir.path}/qr_${widget.tenantId}_${DateTime.now().millisecondsSinceEpoch}.png');
      await file.writeAsBytes(bytes);
      return file;
    } catch (e) {
      debugPrint('Error saving temp QR: $e');
      return null;
    }
  }

  Future<void> _saveToGallery() async {
    setState(() => _isSaving = true);
    
    try {
      if (kIsWeb) {
        final bytes = await _captureQrBytes();
        if (bytes != null) {
          await saveAndLaunchFile(bytes, 'QR_${widget.tenantName.replaceAll(' ', '_')}.png');
          if (mounted) Navigator.pop(context);
          return;
        }
      }

      final file = await _captureQrImage();
      if (file == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal menyimpan QR Code')),
          );
        }
        return;
      }
      
      // Mobile logic
      final downloadsDir = io.Directory('/storage/emulated/0/Download');
      if (await downloadsDir.exists()) {
        await file.copy('${downloadsDir.path}/QR_${widget.tenantName.replaceAll(' ', '_')}_${DateTime.now().millisecondsSinceEpoch}.png');
        if (mounted) {
          Navigator.pop(context);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('QR Code disimpan ke Downloads'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      } else {
        await Share.shareXFiles([XFile(file.path)], text: 'QR Code ${widget.tenantName}');
        if (mounted) Navigator.pop(context);
      }
    } catch (e) {
      debugPrint('Error saving QR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<void> _shareViaWhatsApp() async {
    setState(() => _isSaving = true);
    
    try {
      if (kIsWeb) {
        final bytes = await _captureQrBytes();
        if (bytes != null) {
          // Fallback on web: download the image if sharing not supported or as primary action
          await saveAndLaunchFile(bytes, 'QR_${widget.tenantName.replaceAll(' ', '_')}.png');
          if (mounted) {
             ScaffoldMessenger.of(context).showSnackBar(
               const SnackBar(content: Text('QR Code diunduh')),
             );
             Navigator.pop(context);
          }
          return;
        }
      }

      final file = await _captureQrImage();
      if (file == null) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Gagal membuat gambar QR Code')),
          );
        }
        return;
      }
      
      await Share.shareXFiles(
        [XFile(file.path)],
        text: 'Scan QR Code ini untuk bergabung ke Grup "${widget.tenantName}"\n\nKode: ${widget.tenantId}',
      );
      if (mounted) Navigator.pop(context);
    } catch (e) {
      debugPrint('Error sharing QR: $e');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 24.h),
      child: SingleChildScrollView(
        child: Container(
          padding: EdgeInsets.all(20.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1E293B) : Colors.white,
            borderRadius: BorderRadius.circular(32.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(isDark ? 0.4 : 0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Invite Member',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.primaryColor,
                            letterSpacing: 1.2,
                          ),
                        ),
                        Text(
                          'Grup QR',
                          style: TextStyle(
                            fontSize: 20.sp,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : Colors.grey[800],
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(
                      Icons.close_rounded,
                      color: isDark ? Colors.white : Colors.grey[800],
                    ),
                    style: IconButton.styleFrom(
                      backgroundColor: isDark ? Colors.white10 : Colors.grey[100],
                      padding: EdgeInsets.all(8.w),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 24.h),
              RepaintBoundary(
                key: _qrKey,
                child: Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28.r),
                    border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1), width: 1.5),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withValues(alpha: 0.05),
                        blurRadius: 30,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      // Decorative Header on card
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withValues(alpha: 0.05),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.stars_rounded, color: AppTheme.primaryColor, size: 16.sp),
                            SizedBox(width: 8.w),
                            Flexible(
                              child: Text(
                                widget.tenantName.toUpperCase(),
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  fontWeight: FontWeight.w800,
                                  color: AppTheme.primaryColor,
                                  letterSpacing: 1.1,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 20.h),
                      Stack(
                        alignment: Alignment.center,
                        children: [
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(20.r),
                              border: Border.all(color: Colors.grey[100]!),
                            ),
                            child: QrImageView(
                              data: widget.tenantId,
                              version: QrVersions.auto,
                              size: 180.w,
                              backgroundColor: Colors.white,
                              foregroundColor: const Color(0xFF1E293B),
                              errorStateBuilder: (cxt, err) => Center(child: Text("Error: $err")),
                            ),
                          ),
                          // Optional: Small logo or icon in center
                          Container(
                            padding: EdgeInsets.all(4.w),
                            decoration: const BoxDecoration(color: Colors.white, shape: BoxShape.circle),
                            child: Icon(Icons.qr_code_rounded, color: AppTheme.primaryColor, size: 24.sp),
                          ),
                        ],
                      ),
                      SizedBox(height: 20.h),
                        InkWell(
                          onTap: () {
                            Clipboard.setData(ClipboardData(text: widget.tenantId));
                            Navigator.pop(context); // Close dialog to see SnackBar clearly
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('ID Grup berhasil disalin'),
                                behavior: SnackBarBehavior.floating,
                                duration: Duration(seconds: 2),
                              ),
                            );
                          },
                          borderRadius: BorderRadius.circular(16.r),
                          child: Container(
                            width: double.infinity,
                            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1E293B),
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Flexible(
                                  child: Text(
                                    widget.tenantId,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.white,
                                      letterSpacing: 2,
                                    ),
                                    textAlign: TextAlign.center,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                SizedBox(width: 8.w),
                                Icon(Icons.copy_rounded, color: Colors.white60, size: 14.sp),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 24.h),
              Text(
                'Siapapun yang memiliki kode ini dapat\nmengajukan bergabung ke grup ini.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: isDark ? Colors.white60 : Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 32.h),
              Wrap(
                spacing: 12.w,
                runSpacing: 12.h,
                alignment: WrapAlignment.center,
                children: [
                  SizedBox(
                    width: 120.w,
                    child: _buildActionBtn(
                      onPressed: _saveToGallery,
                      icon: Icons.download_rounded,
                      label: 'Simpan',
                      color: Colors.blue,
                      isLoading: _isSaving,
                    ),
                  ),
                  SizedBox(
                    width: 120.w,
                    child: _buildActionBtn(
                      onPressed: _shareViaWhatsApp,
                      icon: Icons.share_rounded,
                      label: 'Bagikan',
                      color: const Color(0xFF25D366),
                      isLoading: _isSaving,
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

  Widget _buildActionBtn({
    required VoidCallback onPressed,
    required IconData icon,
    required String label,
    required Color color,
    bool isLoading = false,
  }) {
    return ElevatedButton(
      onPressed: isLoading ? null : onPressed,
      style: ElevatedButton.styleFrom(
        backgroundColor: color.withValues(alpha: 0.1),
        foregroundColor: color,
        elevation: 0,
        padding: EdgeInsets.symmetric(vertical: 14.h, horizontal: 4.w),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      ),
      child: isLoading
          ? SizedBox(width: 18.w, height: 18.w, child: CircularProgressIndicator(strokeWidth: 2, color: color))
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(icon, size: 18.sp),
                  SizedBox(width: 8.w),
                  Text(label, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp)),
                ],
              ),
            ),
    );
  }
}
