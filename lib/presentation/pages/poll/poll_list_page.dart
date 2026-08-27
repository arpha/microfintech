import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/poll_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:intl/intl.dart';
import 'package:microfintech/presentation/widgets/inactive_notice_sheet.dart';
import 'package:microfintech/presentation/pages/poll/create_poll_dialog.dart';

class PollListPage extends StatefulWidget {
  const PollListPage({super.key});

  @override
  State<PollListPage> createState() => _PollListPageState();
}

class _PollListPageState extends State<PollListPage> {
  final _firestoreService = FirestoreService();

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;
  bool get _isKetua => _currentUser?.isKetua ?? false;

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Polling Grup'),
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
                onPressed: () => CreatePollDialog.show(context),
                icon: const Icon(Icons.add_rounded, color: Colors.white),
                label: Text(
                  'Buat Polling',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                backgroundColor: Colors.transparent,
                elevation: 0,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
              ),
            )
          : null,
      body: Stack(
        children: [
          // Base Background Color
          Container(
            color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
          ),

          // Header Gradient Container (Standard matching Kas / Emergency / Broadcast)
          Container(
            height: 240.h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.secondaryColor,
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(32.r),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -50.h,
                  right: -50.w,
                  child: Container(
                    width: 200.w,
                    height: 200.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.06),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 20.h,
                  left: -30.w,
                  child: Container(
                    width: 130.w,
                    height: 130.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Content Stream
          Padding(
            padding: EdgeInsets.fromLTRB(20.w, MediaQuery.of(context).padding.top + 56.h, 20.w, 0),
            child: StreamBuilder<List<PollModel>>(
              stream: _firestoreService.getPollsStream(_tenantId!),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator(color: Colors.white));
                }

                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return Center(
                    child: Container(
                      padding: EdgeInsets.all(28.w),
                      decoration: BoxDecoration(
                        color: isDark ? const Color(0xFF1E293B) : Colors.white,
                        borderRadius: BorderRadius.circular(24.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.06),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: EdgeInsets.all(18.w),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryColor.withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.how_to_vote_rounded,
                              size: 44.sp,
                              color: AppTheme.primaryColor,
                            ),
                          ),
                          SizedBox(height: 16.h),
                          Text(
                            'Belum Ada Polling',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            'Musyawarah dan suara Anda sangat penting untuk kemajuan grup.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey[600],
                              height: 1.4,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                final polls = snapshot.data!;
                final activePolls = polls.where((p) => p.canVote).toList();
                final expiredPolls = polls.where((p) => !p.canVote).toList();

                activePolls.sort((a, b) => a.deadline.compareTo(b.deadline));
                expiredPolls.sort((a, b) => b.deadline.compareTo(a.deadline));

                return CustomScrollView(
                  physics: const BouncingScrollPhysics(),
                  slivers: [
                    if (activePolls.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 12.h, top: 12.h),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(6.w),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.whatshot_rounded, color: Colors.white, size: 16.sp),
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                'Sedang Berlangsung',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.white,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.25),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Text(
                                  '${activePolls.length}',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildPollCard(activePolls[index], isActive: true, isDark: isDark),
                          childCount: activePolls.length,
                        ),
                      ),
                    ],

                    if (expiredPolls.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.only(bottom: 12.h, top: 20.h),
                          child: Row(
                            children: [
                              Icon(
                                Icons.history_rounded,
                                color: isDark ? Colors.white70 : const Color(0xFF475569),
                                size: 18.sp,
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                'Riwayat Polling',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white70 : const Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (context, index) => _buildPollCard(expiredPolls[index], isActive: false, isDark: isDark),
                          childCount: expiredPolls.length,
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
    );
  }

  Widget _buildPollCard(PollModel poll, {required bool isActive, required bool isDark}) {
    final remaining = poll.deadline.difference(DateTime.now());

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 15,
            offset: const Offset(0, 6),
          ),
        ],
        border: Border.all(
          color: isActive
              ? AppTheme.primaryColor.withOpacity(0.2)
              : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.12)),
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            if (_currentUser?.isActive == false) {
              InactiveNoticeSheet.show(context, 'mengikuti Polling');
              return;
            }
            context.push('/polls/${poll.id}');
          },
          borderRadius: BorderRadius.circular(20.r),
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header: Poll Icon + Title & Creator + Active Badge
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppTheme.primaryColor.withOpacity(0.1)
                            : Colors.grey.withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isActive ? Icons.how_to_vote_rounded : Icons.poll_outlined,
                        color: isActive ? AppTheme.primaryColor : Colors.grey,
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Text(
                                  poll.title,
                                  style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.bold,
                                    color: isDark ? Colors.white : const Color(0xFF0F172A),
                                    height: 1.25,
                                  ),
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? Colors.green.withOpacity(0.1)
                                      : Colors.grey.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8.r),
                                  border: Border.all(
                                    color: isActive
                                        ? Colors.green.withOpacity(0.2)
                                        : Colors.grey.withOpacity(0.2),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      width: 6.w,
                                      height: 6.w,
                                      decoration: BoxDecoration(
                                        color: isActive ? Colors.green : Colors.grey,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(width: 4.w),
                                    Text(
                                      isActive ? 'Aktif' : 'Selesai',
                                      style: TextStyle(
                                        fontSize: 10.sp,
                                        color: isActive ? Colors.green[700] : Colors.grey[600],
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            'Oleh ${poll.creatorName}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: isDark ? Colors.white54 : Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Description Box (If available)
                if (poll.description != null && poll.description!.isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey[50],
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(
                        color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.1),
                      ),
                    ),
                    child: Text(
                      poll.description!,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: isDark ? Colors.white70 : Colors.grey[700],
                        height: 1.4,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],

                SizedBox(height: 14.h),
                Divider(height: 1, color: isDark ? Colors.white10 : Colors.grey[100]),
                SizedBox(height: 12.h),

                // Footer: Countdown Timer / Expiry Date + Action Button
                Row(
                  children: [
                    Icon(
                      Icons.access_time_rounded,
                      size: 14.sp,
                      color: isActive ? Colors.orange : Colors.grey,
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      isActive
                          ? 'Berakhir ${_formatDuration(remaining)}'
                          : 'Berakhir ${DateFormat('d MMM yyyy, HH:mm', 'id_ID').format(poll.deadline)}',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: isActive ? Colors.orange[700] : Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
                      decoration: BoxDecoration(
                        color: isActive
                            ? AppTheme.primaryColor.withOpacity(0.1)
                            : (isDark ? Colors.white10 : Colors.grey[100]),
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isActive ? Icons.how_to_vote_outlined : Icons.visibility_outlined,
                            size: 14.sp,
                            color: isActive ? AppTheme.primaryColor : (isDark ? Colors.white70 : Colors.grey[600]),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            isActive ? 'Ikuti Vote' : 'Lihat Hasil',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold,
                              color: isActive ? AppTheme.primaryColor : (isDark ? Colors.white70 : Colors.grey[600]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _formatDuration(Duration duration) {
    if (duration.inDays > 0) {
      return 'dalam ${duration.inDays} hari lagi';
    } else if (duration.inHours > 0) {
      return 'dalam ${duration.inHours} jam lagi';
    } else if (duration.inMinutes > 0) {
      return 'dalam ${duration.inMinutes} menit lagi';
    } else {
      return 'sebentar lagi';
    }
  }
}
