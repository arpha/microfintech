import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/app_config.dart';
import 'package:microfintech/data/models/broadcast_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/presentation/widgets/attachment_viewer.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';

class BroadcastDetailPage extends StatefulWidget {
  final String broadcastId;
  const BroadcastDetailPage({super.key, required this.broadcastId});

  @override
  State<BroadcastDetailPage> createState() => _BroadcastDetailPageState();
}

class _BroadcastDetailPageState extends State<BroadcastDetailPage> {
  final _firestoreService = FirestoreService();
  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;
  bool get _isKetua => _currentUser?.isKetua ?? false;
  bool _hasMarkedRead = false;

  @override
  void initState() {
    super.initState();
    // Mark as read is handled in the stream builder to ensure we have the data first
  }

  void _markAsRead(BroadcastModel broadcast) {
    if (_hasMarkedRead || _tenantId == null || _currentUser?.linkedMemberId == null) return;
    if (broadcast.readBy.contains(_currentUser!.linkedMemberId)) {
      _hasMarkedRead = true;
      return;
    }

    _hasMarkedRead = true;
    _firestoreService.markBroadcastAsRead(_tenantId!, broadcast.id, _currentUser!.linkedMemberId!);
  }

  void _shareBroadcast(BroadcastModel broadcast) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    
    String message = '📢 *INFORMASI*\n';
    message += '${broadcast.title}\n';
    message += '🗓 ${dateFormat.format(broadcast.createdAt)}\n\n';
    message += '${broadcast.body}\n';
    
    message += '\nBaca selengkapnya di aplikasi *SiGuyub*!\n';
    
    // Tentukan domain berdasarkan Environment (Dev vs Prod)
    final domain = AppConfig.instance.isProd 
        ? 'microfintech-prod.web.app' 
        : 'microfintech-paguyuban.web.app';

    // Link HTTPS
    message += '\nLink: https://$domain/broadcasts/${broadcast.id}';

    Share.share(message);
  }

  void _showExportDialog() {
    if (!_isKetua) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Row(
          children: [
            const Icon(Icons.star, color: Colors.amber),
            SizedBox(width: 8.w),
            const Text('Fitur Premium'),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Export Data Pembaca',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp),
            ),
            SizedBox(height: 8.h),
            const Text('Fitur untuk mengunduh daftar pembaca dalam format Excel akan segera hadir sebagai fitur Premium.'),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('OK')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return StreamBuilder<List<BroadcastModel>>(
      stream: _firestoreService.getBroadcastsStream(_tenantId!), 
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final broadcast = snapshot.data?.where((b) => b.id == widget.broadcastId).firstOrNull;

        if (broadcast == null) {
          return Scaffold(
          appBar: AppBar(title: const Text('Informasi')),
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text('Informasi tidak ditemukan'),
                  SizedBox(height: 16.h),
                  ElevatedButton(
                    onPressed: () => context.go('/dashboard'),
                    child: const Text('Kembali ke Dashboard'),
                  ),
                ],
              ),
            ),
          );
        }

        // Side effect: Mark as read
        WidgetsBinding.instance.addPostFrameCallback((_) => _markAsRead(broadcast));

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: const Text('Detail Informasi'),
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            foregroundColor: isDark ? Colors.white : AppTheme.primaryColor,
            actions: [
              IconButton(
                icon: const Icon(Icons.share_rounded),
                onPressed: () => _shareBroadcast(broadcast),
                tooltip: 'Bagikan',
              ),
              if (_isKetua)
                IconButton(
                  icon: const Icon(Icons.download_rounded),
                  onPressed: _showExportDialog,
                  tooltip: 'Export Pembaca',
                ),
            ],
          ),
          body: Container(
            width: double.infinity,
            height: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: isDark
                    ? [
                        const Color(0xFF0F172A),
                        const Color(0xFF1E293B),
                        Color.lerp(const Color(0xFF1E293B), AppTheme.primaryColor.withOpacity(0.2), 0.2)!,
                      ]
                    : [
                        const Color(0xFFF8FAFC),
                        Color.lerp(const Color(0xFFF8FAFC), AppTheme.primaryColor.withOpacity(0.1), 0.1)!,
                        const Color(0xFFFFFFFF),
                      ],
              ),
            ),
            child: Stack(
              children: [
                // Decorative elements
                Positioned(
                  top: -80.h,
                  right: -80.w,
                  child: Container(
                    width: 250.w,
                    height: 250.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [AppTheme.primaryColor.withOpacity(0.1), Colors.transparent],
                      ),
                    ),
                  ),
                ),

                // Content
                ListView(
                  padding: EdgeInsets.fromLTRB(20.w, ScreenUtil().statusBarHeight + 80.h, 20.w, 32.h),
                  physics: const BouncingScrollPhysics(),
                  children: [
                    // Header Card
                    _buildHeaderCard(broadcast, isDark),
                    SizedBox(height: 24.h),

                    // Body Card
                    _buildBodyCard(broadcast, isDark),
                    SizedBox(height: 24.h),

                    // Native Ad
                    const NativeAdWidget(margin: EdgeInsets.only(bottom: 24)),

                    // Attachment
                    if (broadcast.attachmentUrl != null) ...[
                      _buildAttachmentSection(broadcast, isDark),
                      SizedBox(height: 24.h),
                    ],

                    // Read Stats (Ketua Only)
                    if (_isKetua) ...[
                      _buildReadStats(broadcast, isDark),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeaderCard(BroadcastModel broadcast, bool isDark) {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252539) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Icon(Icons.campaign_rounded, color: Colors.white, size: 32.sp),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  broadcast.title,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '${DateFormat('dd MMM yyyy, HH:mm').format(broadcast.createdAt)}',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                ),
                Text(
                  'Oleh: ${broadcast.senderName}',
                  style: TextStyle(fontSize: 12.sp, color: AppTheme.primaryColor, fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBodyCard(BroadcastModel broadcast, bool isDark) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Pesan:',
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.grey : Colors.grey[600],
            ),
          ),
          SizedBox(height: 12.h),
          Text(
            broadcast.body,
            style: TextStyle(
              fontSize: 16.sp,
              color: isDark ? Colors.white.withOpacity(0.9) : Colors.black87,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildAttachmentSection(BroadcastModel broadcast, bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: EdgeInsets.only(left: 8.w, bottom: 12.h),
          child: Text(
            'Lampiran Dokumen',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
        ),
        InkWell(
          onTap: () => showAttachmentViewer(context, url: broadcast.attachmentUrl!, type: broadcast.attachmentType ?? 'image'),
          borderRadius: BorderRadius.circular(20.r),
          child: Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF1E293B) : Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(
                color: AppTheme.primaryColor.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: (broadcast.attachmentType == 'pdf' ? Colors.red : Colors.blue).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    broadcast.attachmentType == 'pdf' ? Icons.picture_as_pdf_rounded : Icons.image_rounded,
                    color: broadcast.attachmentType == 'pdf' ? Colors.red : Colors.blue,
                    size: 28.sp,
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Lihat Lampiran',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.sp,
                          color: isDark ? Colors.white : Colors.black87,
                        ),
                      ),
                      Text(
                        'Tipe: ${broadcast.attachmentType?.toUpperCase() ?? "FILE"}',
                        style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                      ),
                    ],
                  ),
                ),
                Icon(Icons.open_in_new_rounded, size: 20.sp, color: Colors.grey),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildReadStats(BroadcastModel broadcast, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: Theme(
          data: ThemeData(
            dividerColor: Colors.transparent,
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppTheme.primaryColor,
              brightness: isDark ? Brightness.dark : Brightness.light,
            ),
          ),
          child: ExpansionTile(
            title: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: Colors.green.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.visibility_rounded, color: Colors.green, size: 20.sp),
                ),
                SizedBox(width: 12.w),
                Text(
                  'Dilihat oleh ${broadcast.readBy.length} orang',
                  style: TextStyle(
                    fontWeight: FontWeight.bold, 
                    fontSize: 15.sp,
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
            children: [
              StreamBuilder<List<MemberModel>>(
                stream: _firestoreService.getMembersStream(_tenantId!),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
                  
                  final allMembers = snapshot.data!;
                  final readMembers = allMembers.where((m) => broadcast.readBy.contains(m.id)).toList();
                  
                  if (readMembers.isEmpty) {
                    return Padding(
                      padding: EdgeInsets.all(24.w),
                      child: const Text('Belum ada yang melihat'),
                    );
                  }

                  return ListView.separated(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: readMembers.length,
                    separatorBuilder: (context, index) => Divider(
                      height: 1, 
                      indent: 64.w, 
                      color: isDark ? Colors.white10 : Colors.grey[200],
                    ),
                    itemBuilder: (context, index) {
                      final member = readMembers[index];
                      return ListTile(
                        contentPadding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 4.h),
                        leading: CircleAvatar(
                          radius: 18.r,
                          backgroundColor: AppTheme.primaryColor.withOpacity(0.1),
                          child: Text(
                            member.name[0].toUpperCase(),
                            style: TextStyle(fontSize: 14.sp, color: AppTheme.primaryColor, fontWeight: FontWeight.bold),
                          ),
                        ),
                        title: Text(
                          member.name, 
                          style: TextStyle(
                            fontSize: 14.sp, 
                            color: isDark ? Colors.white : Colors.black87,
                          ),
                        ),
                        trailing: const Icon(Icons.check_circle_rounded, size: 18, color: Colors.green),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
