import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/broadcast_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/presentation/widgets/attachment_viewer.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';

class AnnouncementBanner extends StatefulWidget {
  final String tenantId;
  final String userId;

  const AnnouncementBanner({
    super.key,
    required this.tenantId,
    required this.userId,
  });

  @override
  State<AnnouncementBanner> createState() => _AnnouncementBannerState();
}

class _AnnouncementBannerState extends State<AnnouncementBanner> {
  final _firestoreService = FirestoreService();
  bool _isExpanded = false;
  String? _memberId;

  @override
  void initState() {
    super.initState();
    _loadMemberId();
  }

  Future<void> _loadMemberId() async {
    final member = await _firestoreService.getMemberByUserId(widget.tenantId, widget.userId);
    if (mounted) {
      setState(() => _memberId = member?.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<List<BroadcastModel>>(
      stream: _firestoreService.getBroadcastsStream(widget.tenantId),
      builder: (context, snapshot) {
        if (!snapshot.hasData) return const SizedBox.shrink();

        // Filter out dismissed announcements for this user
        final unreadAnnouncements = snapshot.data!
            .where((b) => !b.dismissedBy.contains(widget.userId))
            .toList();

        if (unreadAnnouncements.isEmpty) return const SizedBox.shrink();

        final latestAnnouncement = unreadAnnouncements.first;
        final otherAnnouncements = unreadAnnouncements.skip(1).toList();
        final hasMore = otherAnnouncements.isNotEmpty;

        return Column(
          children: [
            // Main announcement card (latest)
            _buildAnnouncementCard(latestAnnouncement, isMain: true),
            
            // "See more" button
            if (hasMore && !_isExpanded)
              Padding(
                padding: EdgeInsets.only(top: 8.h),
                child: InkWell(
                  onTap: () => setState(() => _isExpanded = true),
                  borderRadius: BorderRadius.circular(8.r),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 16.w),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.expand_more, color: AppTheme.primaryColor, size: 20.sp),
                        SizedBox(width: 8.w),
                        Text(
                          'Lihat ${otherAnnouncements.length} pengumuman lainnya',
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontWeight: FontWeight.w600,
                            fontSize: 13.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

            // Expanded list
            if (_isExpanded) ...[
              ...otherAnnouncements.map((a) => Padding(
                padding: EdgeInsets.only(top: 8.h),
                child: _buildAnnouncementCard(a, isMain: false),
              )),
              // Collapse button
              Padding(
                padding: EdgeInsets.only(top: 8.h),
                child: InkWell(
                  onTap: () => setState(() => _isExpanded = false),
                  borderRadius: BorderRadius.circular(8.r),
                  child: Container(
                    padding: EdgeInsets.symmetric(vertical: 10.h, horizontal: 16.w),
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.expand_less, color: Colors.grey[600], size: 20.sp),
                        SizedBox(width: 8.w),
                        Text(
                          'Sembunyikan',
                          style: TextStyle(
                            color: Colors.grey[600],
                            fontWeight: FontWeight.w500,
                            fontSize: 13.sp,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],

            SizedBox(height: 16.h),
          ],
        );
      },
    );
  }

  Widget _buildAnnouncementCard(BroadcastModel announcement, {required bool isMain}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      decoration: BoxDecoration(
        gradient: isMain
            ? LinearGradient(
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.secondaryColor.withOpacity(0.8),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              )
            : null,
        color: isMain 
            ? null 
            : (isDark ? const Color(0xFF1E293B) : Colors.blue.shade50),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: (isMain ? AppTheme.primaryColor : Colors.black).withOpacity(isMain ? 0.3 : 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: isMain 
              ? Colors.white.withOpacity(0.2) 
              : (isDark ? Colors.white.withOpacity(0.05) : Colors.transparent),
        ),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: Stack(
          children: [
            if (isMain)
              Positioned(
                top: -20.h,
                right: -20.w,
                child: Container(
                  width: 100.w,
                  height: 100.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: Colors.white.withOpacity(0.1),
                  ),
                ),
              ),
            InkWell(
              onTap: () => _showAnnouncementDetail(announcement, isMain),
              child: Padding(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: isMain 
                                ? Colors.white.withOpacity(0.2)
                                : AppTheme.primaryColor.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(
                            Icons.campaign_rounded,
                            color: isMain ? Colors.white : AppTheme.primaryColor,
                            size: 22.sp,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                announcement.title,
                                style: TextStyle(
                                  color: isMain ? Colors.white : (isDark ? Colors.white : Colors.black87),
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                '${DateFormat('dd MMM, HH:mm').format(announcement.createdAt)} • ${announcement.senderName}',
                                style: TextStyle(
                                  color: isMain 
                                      ? Colors.white.withOpacity(0.8) 
                                      : Colors.grey[600],
                                  fontSize: 11.sp,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: () => _dismissAnnouncement(announcement),
                            borderRadius: BorderRadius.circular(20.r),
                            child: Container(
                              padding: EdgeInsets.all(4.w),
                              child: Icon(
                                Icons.close_rounded,
                                color: isMain ? Colors.white70 : Colors.grey[500],
                                size: 20.sp,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),
                    Text(
                      announcement.body,
                      style: TextStyle(
                        color: isMain ? Colors.white.withOpacity(0.95) : (isDark ? Colors.white70 : Colors.black87),
                        fontSize: 13.sp,
                        height: 1.5,
                      ),
                      maxLines: 4,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (announcement.attachmentUrl != null) ...[
                      SizedBox(height: 12.h),
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.symmetric(vertical: 6.h, horizontal: 10.w),
                            decoration: BoxDecoration(
                              color: isMain 
                                  ? Colors.white.withOpacity(0.15)
                                  : (isDark ? Colors.white10 : Colors.white),
                              borderRadius: BorderRadius.circular(10.r),
                              border: isMain ? null : Border.all(color: Colors.grey.shade300),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  announcement.attachmentType == 'pdf' ? Icons.picture_as_pdf : Icons.image,
                                  color: isMain ? Colors.white : Colors.redAccent,
                                  size: 16.sp,
                                ),
                                SizedBox(width: 6.w),
                                Text(
                                  'Lihat Lampiran',
                                  style: TextStyle(
                                    color: isMain ? Colors.white : AppTheme.primaryColor,
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const Spacer(),
                          TextButton(
                            onPressed: () => _dismissAnnouncement(announcement),
                            style: TextButton.styleFrom(
                              foregroundColor: isMain ? Colors.white70 : Colors.green,
                              padding: EdgeInsets.symmetric(horizontal: 8.w),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.check_circle_outline_rounded, size: 14.sp),
                                SizedBox(width: 4.w),
                                Text('Sudah baca', style: TextStyle(fontSize: 11.sp, fontWeight: FontWeight.bold)),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ] else ...[
                      SizedBox(height: 8.h),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => _dismissAnnouncement(announcement),
                          style: TextButton.styleFrom(
                            foregroundColor: isMain ? Colors.white70 : Colors.green,
                            padding: EdgeInsets.symmetric(horizontal: 8.w),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.check_circle_outline_rounded, size: 14.sp),
                              SizedBox(width: 4.w),
                              const Text('Sudah baca', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAnnouncementDetail(BroadcastModel announcement, bool isMain) {
    showDialog(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: Theme.of(dialogContext).cardColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        child: Container(
          constraints: BoxConstraints(maxHeight: 0.7.sh),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Header
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF4A90D9), Color(0xFF1E6BB8)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Icon(
                        Icons.campaign_rounded,
                        color: Colors.white,
                        size: 24.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            announcement.title,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '${DateFormat('dd MMM yyyy, HH:mm').format(announcement.createdAt)}',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.sp,
                            ),
                          ),
                          Text(
                            'Oleh: ${announcement.senderName}',
                            style: TextStyle(
                              color: Colors.white70,
                              fontSize: 12.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close, color: Colors.white),
                    ),
                  ],
                ),
              ),
              // Body - Scrollable
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SelectableText(
                        announcement.body,
                        style: TextStyle(
                          fontSize: 14.sp,
                          height: 1.6,
                          color: Theme.of(dialogContext).textTheme.bodyLarge?.color,
                        ),
                      ),
                      
                      // Native Ad in Announcement Dialog
                      const NativeAdWidget(height: 100, margin: EdgeInsets.only(top: 16)),

                      // Attachment button
                      if (announcement.attachmentUrl != null) ...[
                        SizedBox(height: 16.h),
                        Divider(color: Theme.of(dialogContext).dividerColor),
                        SizedBox(height: 12.h),
                        InkWell(
                          onTap: () {
                            Navigator.of(dialogContext).pop();
                            showAttachmentViewer(
                              this.context, 
                              url: announcement.attachmentUrl!, 
                              type: announcement.attachmentType ?? 'image'
                            );
                          },
                          borderRadius: BorderRadius.circular(8.r),
                          child: Container(
                            padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withValues(alpha: 0.1),
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.3)),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  announcement.attachmentType == 'pdf' 
                                      ? Icons.picture_as_pdf 
                                      : Icons.image,
                                  color: announcement.attachmentType == 'pdf' ? Colors.redAccent : AppTheme.primaryColor,
                                  size: 20.sp,
                                ),
                                SizedBox(width: 8.w),
                                Text(
                                  'Buka Lampiran',
                                  style: TextStyle(
                                    color: AppTheme.primaryColor,
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              // Footer - Dismiss button
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Theme.of(dialogContext).cardColor,
                  borderRadius: BorderRadius.vertical(bottom: Radius.circular(16.r)),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(dialogContext).pop();
                      _dismissAnnouncement(announcement);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppTheme.primaryColor,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    child: Text(
                      'Sudah Dibaca',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _dismissAnnouncement(BroadcastModel announcement) async {
    try {
      await _firestoreService.dismissBroadcast(
        widget.tenantId,
        announcement.id,
        widget.userId,
      );

      // Award Points for reading
      if (_memberId != null) {
        await _firestoreService.markBroadcastAsRead(
          widget.tenantId,
          announcement.id,
          _memberId!,
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menutup pengumuman: $e')),
        );
      }
    }
  }
}
