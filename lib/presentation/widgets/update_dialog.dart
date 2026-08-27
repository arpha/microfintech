import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/app/theme.dart';

class UpdateDialog extends StatelessWidget {
  final bool force;
  final String updateUrl;

  const UpdateDialog({
    super.key,
    required this.force,
    required this.updateUrl,
  });

  Future<void> _launchUpdateUrl() async {
    final uri = Uri.parse(updateUrl);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopScope(
      canPop: !force,
      child: AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
        backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
        title: Column(
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                force ? Icons.system_update_rounded : Icons.update_rounded,
                color: AppTheme.primaryColor,
                size: 40.sp,
              ),
            ),
            SizedBox(height: 16.h),
            Text(
              force ? 'Pembaruan Wajib' : 'Tersedia Pembaruan',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18.sp,
                color: isDark ? Colors.white : Colors.black87,
              ),
            ),
          ],
        ),
        content: Text(
          force
              ? 'Versi aplikasi Anda sudah terlalu lama dan tidak lagi didukung. Silakan perbarui aplikasi ke versi terbaru untuk melanjutkan.'
              : 'Versi terbaru aplikasi sudah tersedia dengan fitur dan perbaikan terbaru. Apakah Anda ingin memperbarui sekarang?',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 14.sp,
            color: isDark ? Colors.grey[400] : Colors.grey[600],
          ),
        ),
        actionsPadding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton(
                onPressed: _launchUpdateUrl,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: Text('Perbarui Sekarang', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp)),
              ),
              if (!force) ...[
                SizedBox(height: 8.h),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(
                    'Nanti Saja',
                    style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
