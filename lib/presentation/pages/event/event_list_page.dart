import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/event_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:intl/intl.dart';

class EventListPage extends StatefulWidget {
  const EventListPage({super.key});

  @override
  State<EventListPage> createState() => _EventListPageState();
}

class _EventListPageState extends State<EventListPage> {
  final _firestoreService = FirestoreService();

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;
  bool get _isKetua => _currentUser?.isKetua ?? false;

  // Premium color palette
  static const _upcomingGradient = [Color(0xFF10B981), Color(0xFF059669)];

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Acara & Kehadiran'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        centerTitle: true,
      ),
      floatingActionButton: _isKetua
          ? Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16.r),
                gradient: LinearGradient(
                  colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                boxShadow: [
                  BoxShadow(
                    color: AppTheme.primaryColor.withOpacity(0.3),
                    blurRadius: 12,
                    offset: const Offset(0, 6),
                  ),
                ],
              ),
              child: FloatingActionButton.extended(
                onPressed: () => context.push('/events/create'),
                icon: const Icon(Icons.add_rounded),
                label: const Text('Buat Undangan', style: TextStyle(fontWeight: FontWeight.bold)),
                backgroundColor: Colors.transparent,
                elevation: 0,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              ),
            )
          : null,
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
              top: -100.h,
              right: -100.w,
              child: Container(
                width: 300.w,
                height: 300.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [AppTheme.primaryColor.withOpacity(0.1), Colors.transparent],
                  ),
                ),
              ),
            ),
            Positioned(
              top: 100.h,
              left: -50.w,
              child: Container(
                width: 200.w,
                height: 200.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    colors: [AppTheme.secondaryColor.withOpacity(0.05), Colors.transparent],
                  ),
                ),
              ),
            ),

            // Content
            Padding(
              padding: EdgeInsets.fromLTRB(20.w, 100.h, 20.w, 0),
              child: StreamBuilder<List<EventModel>>(
                stream: _firestoreService.getEventsStream(_tenantId!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
                  }

                  if (!snapshot.hasData || snapshot.data!.isEmpty) {
                    return _buildEmptyState(isDark);
                  }

                  final events = snapshot.data!;
                  final memberId = _currentUser?.linkedMemberId;

                  final visibleEvents = events.where((e) {
                    final isCreator = e.createdBy == _currentUser?.id;
                    return isCreator || e.isUserInvited(memberId);
                  }).toList();

                  final upcomingEvents =
                      visibleEvents.where((e) => !e.isPast || e.isToday).toList();
                  final pastEvents =
                      visibleEvents.where((e) => e.isPast && !e.isToday).toList();

                  return CustomScrollView(
                    physics: const BouncingScrollPhysics(),
                    slivers: [
                      if (upcomingEvents.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 12.h, top: 20.h),
                            child: _buildSectionHeader(
                              'Acara Mendatang',
                              Icons.event_available_rounded,
                              [AppTheme.primaryColor, AppTheme.secondaryColor],
                              upcomingEvents.length,
                            ),
                          ),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildEventCard(
                              upcomingEvents[index],
                              isUpcoming: true,
                              index: index,
                              isDark: isDark,
                            ),
                            childCount: upcomingEvents.length,
                          ),
                        ),
                      ],
                      
                      if (pastEvents.isNotEmpty) ...[
                        SliverToBoxAdapter(
                          child: Padding(
                            padding: EdgeInsets.only(bottom: 12.h, top: 24.h),
                            child: _buildSectionHeader(
                              'Acara Sebelumnya',
                              Icons.history_rounded,
                              [Colors.grey.shade600, Colors.grey.shade700],
                              pastEvents.length,
                            ),
                          ),
                        ),
                        SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) => _buildEventCard(
                              pastEvents[index],
                              isUpcoming: false,
                              index: index,
                              isDark: isDark,
                            ),
                            childCount: pastEvents.length,
                          ),
                        ),
                      ],
                      
                      SliverPadding(padding: EdgeInsets.only(bottom: 100.h)),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Container(
        padding: EdgeInsets.all(32.w),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF1E293B) : Colors.white,
          borderRadius: BorderRadius.circular(24.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.event_note_rounded, size: 48.sp, color: Colors.grey[400]),
            ),
            SizedBox(height: 16.h),
            Text(
              'Belum ada acara',
              style: TextStyle(
                fontSize: 16.sp, 
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : Colors.grey[800],
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              _isKetua 
                ? 'Buat undangan acara untuk mengundang anggota komunitas Anda.' 
                : 'Tunggu admin membuat undangan acara.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13.sp, color: Colors.grey[500]),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(
      String title, IconData icon, List<Color> colors, int count) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: colors),
            borderRadius: BorderRadius.circular(10.r),
            boxShadow: [
              BoxShadow(
                color: colors[0].withOpacity(0.3),
                blurRadius: 8,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Icon(icon, color: Colors.white, size: 16.sp),
        ),
        SizedBox(width: 12.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
            color: colors[0],
          ),
        ),
        const Spacer(),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: colors[0].withOpacity(0.1),
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Text(
            '$count acara',
            style: TextStyle(
              fontSize: 12.sp,
              color: colors[0],
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildEventCard(EventModel event,
      {required bool isUpcoming, required int index, required bool isDark}) {
    final dateFormat = DateFormat('dd MMM yyyy', 'id_ID');
    final timeFormat = DateFormat('HH:mm', 'id_ID');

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

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 300 + (index * 100)),
      builder: (context, value, child) {
        return Transform.translate(
          offset: Offset(0, 20 * (1 - value)),
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF252539) : Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isDark
                ? Colors.white.withOpacity(0.05)
                : (isUpcoming ? typeGradient[0].withOpacity(0.2) : Colors.grey.shade200),
          ),
          boxShadow: [
            BoxShadow(
              color: isUpcoming
                  ? typeGradient[0].withOpacity(0.1)
                  : Colors.black.withOpacity(0.05),
              blurRadius: 15,
              offset: const Offset(0, 5),
            ),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => context.push('/events/${event.id}'),
            borderRadius: BorderRadius.circular(16.r),
            child: Padding(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      // Type Icon with gradient
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: isUpcoming
                                ? typeGradient
                                : [Colors.grey.shade400, Colors.grey.shade500],
                          ),
                          borderRadius: BorderRadius.circular(14.r),
                          boxShadow: isUpcoming
                              ? [
                                  BoxShadow(
                                    color: typeGradient[0].withOpacity(0.3),
                                    blurRadius: 8,
                                    offset: const Offset(0, 4),
                                  ),
                                ]
                              : null,
                        ),
                        child: Icon(typeIcon, color: Colors.white, size: 24.sp),
                      ),
                      SizedBox(width: 14.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              event.title,
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: isDark ? Colors.white : Colors.grey.shade800,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              event.eventTypeLabel,
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: isUpcoming ? typeGradient[0] : Colors.grey,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (event.isToday)
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF10B981), Color(0xFF059669)],
                            ),
                            borderRadius: BorderRadius.circular(20.r),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFF10B981).withOpacity(0.3),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.schedule, color: Colors.white, size: 12.sp),
                              SizedBox(width: 4.w),
                              Text(
                                'Hari Ini',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  SizedBox(height: 14.h),
                  // Info Row with glass effect
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: isDark
                          ? Colors.white.withOpacity(0.03)
                          : Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(6.w),
                                decoration: BoxDecoration(
                                  color: (isUpcoming ? typeGradient[0] : Colors.grey)
                                      .withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Icon(
                                  Icons.calendar_today_rounded,
                                  size: 14.sp,
                                  color: isUpcoming ? typeGradient[0] : Colors.grey,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    dateFormat.format(event.eventDate),
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      fontWeight: FontWeight.w600,
                                      color: isDark ? Colors.white70 : Colors.grey.shade700,
                                    ),
                                  ),
                                  Text(
                                    '${timeFormat.format(event.eventDate)} WIB',
                                    style: TextStyle(
                                      fontSize: 11.sp,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        Container(
                          width: 1,
                          height: 30.h,
                          color: Colors.grey.withOpacity(0.2),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(6.w),
                                decoration: BoxDecoration(
                                  color: (isUpcoming ? typeGradient[0] : Colors.grey)
                                      .withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Icon(
                                  event.attendanceMode == AttendanceMode.online
                                      ? Icons.videocam_rounded
                                      : event.attendanceMode == AttendanceMode.hybrid
                                          ? Icons.language_rounded
                                          : Icons.location_on_rounded,
                                  size: 14.sp,
                                  color: isUpcoming ? typeGradient[0] : Colors.grey,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: Text(
                                  event.attendanceMode == AttendanceMode.online
                                      ? 'Online'
                                      : event.attendanceMode == AttendanceMode.hybrid
                                          ? 'Hybrid'
                                          : event.location ?? 'Lokasi TBD',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? Colors.white70 : Colors.grey.shade700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
