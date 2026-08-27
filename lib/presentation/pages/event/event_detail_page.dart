import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/event_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:microfintech/presentation/widgets/inactive_notice_sheet.dart';
import 'package:microfintech/services/ad_service.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:microfintech/app_config.dart';
import 'package:share_plus/share_plus.dart';


class EventDetailPage extends StatefulWidget {
  final String eventId;
  const EventDetailPage({super.key, required this.eventId});

  @override
  State<EventDetailPage> createState() => _EventDetailPageState();
}

class _EventDetailPageState extends State<EventDetailPage> {
  final _firestoreService = FirestoreService();
  bool _isCheckingIn = false;

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;
  bool get _isKetua => _currentUser?.isKetua ?? false;

  Future<void> _checkIn({required bool isOnline}) async {
    if (_tenantId == null || _currentUser?.linkedMemberId == null) return;

    if (_currentUser?.isActive == false) {
      InactiveNoticeSheet.show(context, 'melakukan Presensi');
      return;
    }

    setState(() => _isCheckingIn = true);

    try {
      final record = AttendanceRecord(
        id: _currentUser!.linkedMemberId!,
        eventId: widget.eventId,
        memberId: _currentUser!.linkedMemberId!,
        memberName: _currentUser!.name,
        status: AttendanceStatus.hadir,
        isOnline: isOnline,
        checkedInAt: DateTime.now(),
      );

      await _firestoreService.checkIn(_tenantId!, widget.eventId, record);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Presensi berhasil! (${isOnline ? "Online" : "Langsung"})'),
            backgroundColor: Colors.green,
          ),
        );
        AdService.instance.showInterstitialAd();
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal presensi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingIn = false);
    }
  }

  Future<void> _markIzin(String note) async {
    if (_tenantId == null || _currentUser?.linkedMemberId == null) return;

    if (_currentUser?.isActive == false) {
      InactiveNoticeSheet.show(context, 'mencatat Izin');
      return;
    }

    try {
      final record = AttendanceRecord(
        id: _currentUser!.linkedMemberId!,
        eventId: widget.eventId,
        memberId: _currentUser!.linkedMemberId!,
        memberName: _currentUser!.name,
        status: AttendanceStatus.izin,
        note: note,
        isOnline: false,
      );

      await _firestoreService.checkIn(_tenantId!, widget.eventId, record);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Izin berhasil dicatat'), backgroundColor: Colors.orange),
        );
        AdService.instance.showInterstitialAd();
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mencatat izin: $e')),
        );
      }
    }
  }

  Future<void> _submitRSVP({required AttendanceStatus status, String? note}) async {
    if (_tenantId == null || _currentUser?.linkedMemberId == null) return;

    if (_currentUser?.isActive == false) {
      InactiveNoticeSheet.show(context, 'melakukan Konfirmasi');
      return;
    }

    setState(() => _isCheckingIn = true);

    try {
      final record = AttendanceRecord(
        id: 'rsvp_${_currentUser!.linkedMemberId!}',
        eventId: widget.eventId,
        memberId: _currentUser!.linkedMemberId!,
        memberName: _currentUser!.name,
        status: status,
        type: AttendanceType.rsvp,
        note: note,
        checkedInAt: DateTime.now(),
      );

      await _firestoreService.checkIn(_tenantId!, widget.eventId, record);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Konfirmasi Berhasil: ${status == AttendanceStatus.hadir ? "Akan Hadir" : "Izin"}'),
            backgroundColor: Colors.blue,
          ),
        );
        AdService.instance.showInterstitialAd();
      }

    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal konfirmasi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isCheckingIn = false);
    }
  }

  void _showIzinDialog({required bool isPresence}) {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isPresence ? 'Izin Tidak Hadir (Presensi)' : 'Konfirmasi Izin (RSVP)'),
        content: TextField(
          controller: controller,
          decoration: const InputDecoration(
            labelText: 'Alasan',
            hintText: 'Contoh: Ada urusan keluarga',
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              if (isPresence) {
                _markIzin(controller.text.trim());
              } else {
                _submitRSVP(status: AttendanceStatus.izin, note: controller.text.trim());
              }
            },
            child: const Text('Kirim'),
          ),
        ],
      ),
    );
  }

  Future<void> _openLink(String url) async {
    final uri = Uri.parse(url);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  void _shareEvent(EventModel event) {
    final dateFormat = DateFormat('EEEE, dd MMMM yyyy', 'id_ID');
    final timeFormat = DateFormat('HH:mm', 'id_ID');

    String message = '📢 *ACARA: ${event.title}*\n';
    message += '📌 Jenis: ${event.eventTypeLabel}\n';
    message += '📅 Hari/Tgl: ${dateFormat.format(event.eventDate)}\n';
    message += '⏰ Pukul: ${timeFormat.format(event.eventDate)} WIB\n';
    
    if (event.location != null && event.location!.isNotEmpty) {
      message += '📍 Lokasi: ${event.location}\n';
    }
    
    if (event.description != null && event.description!.isNotEmpty) {
      message += '\n📝 Keterangan:\n${event.description}\n';
    }

    message += '\nYuk, segera konfirmasi kehadiran Anda di aplikasi *SiGuyub*!\n';
    
    // Tentukan domain berdasarkan Environment (Dev vs Prod)
    final domain = AppConfig.instance.isProd 
        ? 'microfintech-prod.web.app' 
        : 'microfintech-paguyuban.web.app';

    // Link HTTPS (Agar biru dan bisa diklik di WhatsApp)
    message += '\nKlik link berikut untuk detail & konfirmasi:\nhttps://$domain/events/${event.id}';

    Share.share(message);
  }

  void _showExportDialog() {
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
              'Export to Excel',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp),
            ),
            SizedBox(height: 8.h),
            const Text('Fitur untuk mengunduh laporan kehadiran dalam format Excel akan segera hadir sebagai fitur Premium.'),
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

    return StreamBuilder<EventModel?>(
      stream: _firestoreService.getEventsStream(_tenantId!).map(
        (events) => events.where((e) => e.id == widget.eventId).firstOrNull,
      ),
      builder: (context, eventSnapshot) {
        if (eventSnapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final event = eventSnapshot.data;
        if (event == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('Acara')),
            body: const Center(child: Text('Acara tidak ditemukan')),
          );
        }

        // Security Check: Only creator or invited members can view
        final memberId = _currentUser?.linkedMemberId;
        final isCreator = event.createdBy == _currentUser?.id;
        if (!isCreator && !event.isUserInvited(memberId)) {
          return Scaffold(
            appBar: AppBar(
              title: const Text('Akses Ditolak'),
              backgroundColor: Colors.orange,
              foregroundColor: Colors.white,
            ),
            body: Center(
              child: Padding(
                padding: EdgeInsets.all(32.w),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.lock_person_outlined, size: 80.sp, color: Colors.orange),
                    SizedBox(height: 24.h),
                    Text(
                      'Undangan Khusus',
                      style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      'Mohon maaf, Anda tidak terdaftar sebagai undangan untuk acara ini.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
                    ),
                    SizedBox(height: 32.h),
                    ElevatedButton(
                      onPressed: () => context.go('/events'),
                      child: const Text('Kembali ke Daftar Acara'),
                    ),
                  ],
                ),
              ),
            ),
          );
        }

        return Scaffold(
          extendBodyBehindAppBar: true,
          appBar: AppBar(
            title: const Text('Detail Acara'),
            backgroundColor: Colors.transparent,
            elevation: 0,
            centerTitle: true,
            foregroundColor: Colors.white,
            actions: [
              IconButton(
                icon: const Icon(Icons.share),
                onPressed: () => _shareEvent(event),
                tooltip: 'Bagikan Acara',
              ),
              if (_isKetua)
                IconButton(
                  icon: const Icon(Icons.download),
                  onPressed: _showExportDialog,
                  tooltip: 'Export ke Excel',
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
                StreamBuilder<List<AttendanceRecord>>(
                  stream: _firestoreService.getAttendanceStream(_tenantId!, widget.eventId),
                  builder: (context, attendanceSnapshot) {
                    final attendance = attendanceSnapshot.data ?? [];
                    
                    final rsvpRecords = attendance.where((a) => a.isRSVP).toList();
                    final presenceRecords = attendance.where((a) => a.isPresence).toList();

                    final myRSVP = _currentUser?.linkedMemberId != null
                        ? rsvpRecords.where((a) => a.memberId == _currentUser!.linkedMemberId).firstOrNull
                        : null;
                    final myPresence = _currentUser?.linkedMemberId != null
                        ? presenceRecords.where((a) => a.memberId == _currentUser!.linkedMemberId).firstOrNull
                        : null;

                    // Stats for RSVP
                    final rsvpHadir = rsvpRecords.where((a) => a.status == AttendanceStatus.hadir).length;
                    final rsvpIzin = rsvpRecords.where((a) => a.status == AttendanceStatus.izin).length;

                    // Stats for Presence
                    final hadirCount = presenceRecords.where((a) => a.status == AttendanceStatus.hadir).length;
                    final onlineCount = presenceRecords.where((a) => a.status == AttendanceStatus.hadir && a.isOnline).length;
                    final offlineCount = hadirCount - onlineCount;
                    final izinCount = presenceRecords.where((a) => a.status == AttendanceStatus.izin).length;

                    return ListView(
                      padding: EdgeInsets.fromLTRB(16.w, 100.h, 16.w, 32.h),
                      physics: const BouncingScrollPhysics(),
                      children: [
                        // Event Info Card
                        _buildEventInfoCard(event),
                        SizedBox(height: 16.h),

                        // Invited List (Only for Private Events)
                        if (!event.isPublic && event.invitedMemberIds != null && event.invitedMemberIds!.isNotEmpty) ...[
                          _buildInvitedList(event.invitedMemberIds!),
                          SizedBox(height: 16.h),
                        ],

                        // RSVP Summary (Ketua only or always?) - matched original logic
                        _buildRSVPSummary(rsvpHadir, rsvpIzin),
                        SizedBox(height: 12.h),

                        // Attendance Summary
                        _buildAttendanceSummary(hadirCount, offlineCount, onlineCount, izinCount),
                        SizedBox(height: 24.h),

                        // RSVP Buttons (From now until H-1)
                        if (_currentUser?.linkedMemberId != null && myRSVP == null && event.canRSVP) ...[
                          Padding(
                            padding: EdgeInsets.only(left: 4.w),
                            child: Text(
                              'Konfirmasi Kehadiran (RSVP)',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.grey[800],
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          _buildRSVPButtons(),
                          SizedBox(height: 24.h),
                        ],

                        // Check-in Buttons (Only on Day H)
                        if (_currentUser?.linkedMemberId != null && myPresence == null && event.isToday) ...[
                          Padding(
                            padding: EdgeInsets.only(left: 4.w),
                            child: Text(
                              'Daftar Hadir (Presensi)',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.grey[800],
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          _buildCheckInButtons(event),
                          SizedBox(height: 24.h),
                        ],

                        // User Status
                        if (myRSVP != null || myPresence != null) ...[
                          Padding(
                            padding: EdgeInsets.only(left: 4.w),
                            child: Text(
                              'Status Anda',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.grey[800],
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          if (myRSVP != null) _buildStatusCard(myRSVP, 'Hasil Konfirmasi:'),
                          if (myRSVP != null && myPresence != null) SizedBox(height: 12.h),
                          if (myPresence != null) _buildStatusCard(myPresence, 'Kehadiran Aktual:'),
                          SizedBox(height: 24.h),
                        ],

                        // Native Ad 
                        // Note: Added original padding/alignment
                        const NativeAdWidget(margin: EdgeInsets.symmetric(vertical: 8)),

                        // Attendance List Header
                        Padding(
                          padding: EdgeInsets.only(left: 4.w),
                          child: Row(
                            children: [
                              Text(
                                'Daftar Kehadiran',
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : Colors.grey[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 8.h),
                        if (attendance.isEmpty)
                          Center(
                            child: Padding(
                              padding: EdgeInsets.all(32.w),
                              child: Column(
                                children: [
                                  Icon(Icons.people_outline_rounded, size: 48.sp, color: Colors.grey[300]),
                                  SizedBox(height: 12.h),
                                  Text(
                                    'Belum ada presensi',
                                    style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          ...attendance.map((record) => _buildAttendanceItem(record)),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildEventInfoCard(EventModel event) {
    final dateFormat = DateFormat('EEEE, dd MMMM yyyy', 'id_ID');
    final timeFormat = DateFormat('HH:mm', 'id_ID');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    IconData typeIcon;
    List<Color> typeGradient;
    switch (event.eventType) {
      case EventType.rapat:
        typeIcon = Icons.groups_rounded;
        typeGradient = [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)];
        break;
      case EventType.kerjaBakti:
        typeIcon = Icons.construction_rounded;
        typeGradient = [const Color(0xFFF59E0B), const Color(0xFFD97706)];
        break;
      case EventType.kumpul:
        typeIcon = Icons.celebration_rounded;
        typeGradient = [const Color(0xFF8B5CF6), const Color(0xFF7C3AED)];
        break;
      default:
        typeIcon = Icons.event_rounded;
        typeGradient = [Colors.grey.shade500, Colors.grey.shade600];
    }

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252539) : Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: typeGradient[0].withOpacity(0.15),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with gradient
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: typeGradient,
              ),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(20.r),
                topRight: Radius.circular(20.r),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(14.r),
                  ),
                  child: Icon(typeIcon, color: Colors.white, size: 28.sp),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        event.title,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Text(
                          event.eventTypeLabel,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          // Content
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildPremiumInfoRow(Icons.calendar_today_rounded, dateFormat.format(event.eventDate), typeGradient[0], isDark),
                SizedBox(height: 8.h),
                _buildPremiumInfoRow(Icons.access_time_rounded, 'Pukul ${timeFormat.format(event.eventDate)} WIB', typeGradient[0], isDark),
                SizedBox(height: 8.h),
                _buildPremiumInfoRow(Icons.person_rounded, 'Dibuat oleh: ${event.creatorName}', typeGradient[0], isDark),
                if (event.location != null) ...[
                  SizedBox(height: 8.h),
                  _buildPremiumInfoRow(Icons.location_on_rounded, event.location!, typeGradient[0], isDark),
                ],
                if (event.onlineLink != null) ...[
                  SizedBox(height: 12.h),
                  InkWell(
                    onTap: () => _openLink(event.onlineLink!),
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Colors.blue.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.link_rounded, size: 18.sp, color: Colors.blue),
                          SizedBox(width: 10.w),
                          Text(
                            'Buka Link Online',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.blue,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Icon(Icons.open_in_new_rounded, size: 16.sp, color: Colors.blue),
                        ],
                      ),
                    ),
                  ),
                ],
                if (event.description != null && event.description!.isNotEmpty) ...[
                  SizedBox(height: 16.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.03) : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Keterangan',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          event.description!,
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: isDark ? Colors.white70 : Colors.grey.shade700,
                            height: 1.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPremiumInfoRow(IconData icon, String text, Color accentColor, bool isDark) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: accentColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(icon, size: 16.sp, color: accentColor),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14.sp,
              color: isDark ? Colors.white70 : Colors.grey.shade700,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInvitedList(List<String> invitedIds) {
    return Card(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
      child: ExpansionTile(
        title: Text(
          'Daftar Undangan (${invitedIds.length} Orang)',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        leading: Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: Colors.blue.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(Icons.people, color: Colors.blue, size: 20.sp),
        ),
        children: [
          StreamBuilder<List<MemberModel>>(
            stream: _firestoreService.getMembersStream(_tenantId!),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Padding(
                  padding: EdgeInsets.all(16.0),
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final allMembers = snapshot.data ?? [];
              final invitedMembers = allMembers
                  .where((m) => invitedIds.contains(m.id))
                  .toList(); // Keep original order if possible, or sort alphabetically
              
              invitedMembers.sort((a, b) => a.name.compareTo(b.name));

              if (invitedMembers.isEmpty) {
                return Padding(
                  padding: EdgeInsets.all(16.w),
                  child: const Text('Data anggota tidak ditemukan'),
                );
              }

              return ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: invitedMembers.length,
                separatorBuilder: (context, index) => const Divider(height: 1),
                itemBuilder: (context, index) {
                  final member = invitedMembers[index];
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.grey.shade200,
                      child: Text(
                        member.name.isNotEmpty ? member.name[0].toUpperCase() : '?',
                        style: TextStyle(color: Colors.grey.shade700, fontWeight: FontWeight.bold),
                      ),
                    ),
                    title: Text(member.name, style: TextStyle(fontSize: 14.sp)),
                    subtitle: member.address != null 
                        ? Text(member.address!, style: TextStyle(fontSize: 12.sp, color: Colors.grey)) 
                        : null,
                    dense: true,
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String text) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        children: [
          Icon(icon, size: 16.sp, color: Colors.grey),
          SizedBox(width: 8.w),
          Expanded(child: Text(text, style: TextStyle(fontSize: 14.sp, color: Colors.grey[700]))),
        ],
      ),
    );
  }

  Widget _buildRSVPSummary(int hadir, int izin) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: AppTheme.primaryColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: AppTheme.primaryColor.withValues(alpha: 0.1)),
      ),
      child: Row(
        children: [
            Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                    Text('Konfirmasi (RSVP)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp, color: AppTheme.primaryColor)),
                    Text('Rencana kehadiran peserta', style: TextStyle(fontSize: 10.sp, color: Colors.grey)),
                ],
            ),
            const Spacer(),
            _buildSummaryMini('Hadir', hadir.toString(), AppTheme.primaryColor),
            SizedBox(width: 16.w),
            _buildSummaryMini('Izin', izin.toString(), Colors.orange),
        ],
      ),
    );
  }

  Widget _buildSummaryMini(String label, String value, Color color) {
      return Column(
          children: [
              Text(value, style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp, color: color)),
              Text(label, style: TextStyle(fontSize: 10.sp, color: color)),
          ],
      );
  }

  Widget _buildAttendanceSummary(int total, int offline, int online, int izin) {
    return Row(
      children: [
        Expanded(child: _buildSummaryCard('Hadir', total.toString(), Colors.green, Icons.check_circle)),
        SizedBox(width: 8.w),
        Expanded(child: _buildSummaryCard('Langsung', offline.toString(), Colors.blue, Icons.location_on)),
        SizedBox(width: 8.w),
        Expanded(child: _buildSummaryCard('Online', online.toString(), Colors.purple, Icons.videocam)),
        SizedBox(width: 8.w),
        Expanded(child: _buildSummaryCard('Izin', izin.toString(), Colors.orange, Icons.event_busy)),
      ],
    );
  }

  Widget _buildSummaryCard(String label, String value, Color color, IconData icon) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withOpacity(isDark ? 0.2 : 0.1),
            color.withOpacity(isDark ? 0.1 : 0.05),
          ],
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: color.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: color, size: 18.sp),
          ),
          SizedBox(height: 8.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          SizedBox(height: 2.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 10.sp,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCheckInButtons(EventModel event) {
    return Column(
      children: [
        if (event.attendanceMode == AttendanceMode.offline || event.attendanceMode == AttendanceMode.hybrid)
          Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: 12.h),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF10B981), Color(0xFF059669)]),
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF10B981).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isCheckingIn ? null : () => _checkIn(isOnline: false),
                borderRadius: BorderRadius.circular(16.r),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.location_on_rounded, color: Colors.white, size: 20.sp),
                      SizedBox(width: 8.w),
                      Text(
                        'Hadir Langsung',
                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        if (event.attendanceMode == AttendanceMode.online || event.attendanceMode == AttendanceMode.hybrid)
          Container(
            width: double.infinity,
            margin: EdgeInsets.only(bottom: 12.h),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [Color(0xFF8B5CF6), Color(0xFF7C3AED)]),
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF8B5CF6).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isCheckingIn ? null : () => _checkIn(isOnline: true),
                borderRadius: BorderRadius.circular(16.r),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.videocam_rounded, color: Colors.white, size: 20.sp),
                      SizedBox(width: 8.w),
                      Text(
                        'Hadir via Online',
                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        SizedBox(
          width: double.infinity,
          child: OutlinedButton(
            onPressed: () => _showIzinDialog(isPresence: true),
            style: OutlinedButton.styleFrom(
              side: const BorderSide(color: Colors.orange, width: 1.5),
              padding: EdgeInsets.symmetric(vertical: 14.h),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.event_busy_rounded, color: Colors.orange, size: 18.sp),
                SizedBox(width: 8.w),
                Text(
                  'Tidak Bisa Hadir (Izin)',
                  style: TextStyle(color: Colors.orange, fontSize: 15.sp, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildRSVPButtons() {
    return Row(
      children: [
        Expanded(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: AppTheme.primaryColor.withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: _isCheckingIn ? null : () => _submitRSVP(status: AttendanceStatus.hadir),
                borderRadius: BorderRadius.circular(16.r),
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.check_circle_rounded, color: Colors.white, size: 18.sp),
                      SizedBox(width: 8.w),
                      Text(
                        'Akan Hadir',
                        style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: OutlinedButton(
            onPressed: _isCheckingIn ? null : () => _showIzinDialog(isPresence: false),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.orange,
              side: const BorderSide(color: Colors.orange, width: 1.5),
              padding: EdgeInsets.symmetric(vertical: 14.h),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.cancel_rounded, color: Colors.orange, size: 18.sp),
                SizedBox(width: 8.w),
                Text(
                  'Izin',
                  style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusCard(AttendanceRecord record, String title) {
    Color statusColor;
    String statusText;
    IconData statusIcon;

    switch (record.status) {
      case AttendanceStatus.hadir:
        statusColor = Colors.green;
        statusText = record.isRSVP 
            ? 'Anda menyatakan AKAN HADIR' 
            : (record.isOnline ? 'Hadir via Online' : 'Hadir Langsung');
        statusIcon = Icons.check_circle;
        break;
      case AttendanceStatus.izin:
        statusColor = Colors.orange;
        statusText = record.isRSVP ? 'Anda menyatakan IZIN' : 'Anda izin tidak hadir';
        statusIcon = Icons.event_busy;
        break;
      default:
        statusColor = Colors.grey;
        statusText = 'Status tidak diketahui';
        statusIcon = Icons.help;
    }

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: statusColor.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: statusColor.withValues(alpha: 0.3)),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
              Text(title, style: TextStyle(fontSize: 10.sp, color: Colors.grey[600], fontWeight: FontWeight.bold)),
              SizedBox(height: 4.h),
              Row(
                children: [
                  Icon(statusIcon, color: statusColor, size: 20.sp),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(statusText, style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.bold, color: statusColor)),
                        if (record.note != null && record.note!.isNotEmpty)
                          Text('Alasan: ${record.note}', style: TextStyle(fontSize: 11.sp, color: Colors.grey[700])),
                      ],
                    ),
                  ),
                ],
              ),
          ],
      ),
    );
  }

  Widget _buildMyAttendanceCard(AttendanceRecord record) {
    // Deprecated? Using _buildStatusCard now loop
    return _buildStatusCard(record, 'Status Kehadiran:');
  }

  Widget _buildAttendanceItem(AttendanceRecord record) {
    Color statusColor;
    String statusText;
    IconData modeIcon;

    switch (record.status) {
      case AttendanceStatus.hadir:
        statusColor = Colors.green;
        statusText = record.isOnline ? 'Online' : 'Langsung';
        modeIcon = record.isOnline ? Icons.videocam : Icons.location_on;
        break;
      case AttendanceStatus.izin:
        statusColor = Colors.orange;
        statusText = 'Izin';
        modeIcon = Icons.event_busy;
        break;
      default:
        statusColor = Colors.grey;
        statusText = 'Belum';
        modeIcon = Icons.help;
    }

    return Card(
      margin: EdgeInsets.only(bottom: 8.h),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: statusColor.withValues(alpha: 0.2),
          child: Icon(modeIcon, color: statusColor, size: 20.sp),
        ),
        title: Row(
          children: [
            Expanded(child: Text(record.memberName)),
            Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                    color: record.isRSVP ? Colors.grey[200] : Colors.green[50],
                    borderRadius: BorderRadius.circular(4.r),
                ),
                child: Text(
                    record.isRSVP ? 'RSVP' : 'PRESENSI', 
                    style: TextStyle(fontSize: 8.sp, fontWeight: FontWeight.bold, color: record.isRSVP ? Colors.grey[600] : Colors.green[700]),
                ),
            ),
          ],
        ),
        subtitle: record.note != null && record.note!.isNotEmpty
            ? Text(record.note!, style: const TextStyle(fontSize: 12))
            : (record.checkedInAt != null ? Text(DateFormat('HH:mm').format(record.checkedInAt!), style: const TextStyle(fontSize: 11)) : null),
        trailing: Container(
          padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: statusColor.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Text(
            statusText,
            style: TextStyle(color: statusColor, fontSize: 12.sp, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}
