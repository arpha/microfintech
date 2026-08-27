import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/task_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:intl/intl.dart';

class TaskDetailPage extends StatefulWidget {
  final String taskId;
  const TaskDetailPage({super.key, required this.taskId});

  @override
  State<TaskDetailPage> createState() => _TaskDetailPageState();
}

class _TaskDetailPageState extends State<TaskDetailPage> {
  final _firestoreService = FirestoreService();
  UserModel? get _currentUser => UserService.instance.currentUser;
  String? get _tenantId => TenantService.instance.currentTenantId;

  Future<void> _updateStatus(TaskModel task, TaskStatus newStatus) async {
    try {
      await _firestoreService.updateTask(_tenantId!, task.copyWith(status: newStatus));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Status diperbarui menjadi ${task.copyWith(status: newStatus).statusLabel}'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
          )
        );
      }
    } catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal memperbarui status: $e')));
    }
  }

  Future<void> _deleteTask() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Tugas'),
        content: const Text('Apakah Anda yakin ingin menghapus tugas ini?'),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        actions: [
          TextButton(onPressed: () => context.pop(false), child: const Text('Batal')),
          TextButton(
            onPressed: () => context.pop(true), 
            child: const Text('Hapus', style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold))
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _firestoreService.deleteTask(_tenantId!, widget.taskId);
        if (mounted) context.pop();
      } catch (e) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menghapus: $e')));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;

    return StreamBuilder<List<TaskModel>>(
      stream: _firestoreService.getTasksStream(_tenantId!),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Scaffold(body: Center(child: CircularProgressIndicator()));
        }

        final task = snapshot.data?.where((t) => t.id == widget.taskId).firstOrNull;
        if (task == null) {
          return Scaffold(appBar: AppBar(), body: const Center(child: Text('Tugas tidak ditemukan')));
        }

        final bool isCreator = task.creatorId == _currentUser?.id;
        final bool isAssignee = task.assigneeId == _currentUser?.linkedMemberId;

        return Scaffold(
          body: Stack(
            children: [
               // Background Gradient
              Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isDark
                        ? [const Color(0xFF0F172A), const Color(0xFF1E293B)]
                        : [const Color(0xFF6366F1), const Color(0xFFF1F5F9)],
                    stops: const [0.0, 0.4],
                  ),
                ),
              ),

              CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: 120.h,
                    floating: false,
                    pinned: true,
                    backgroundColor: Colors.transparent,
                    elevation: 0,
                    flexibleSpace: FlexibleSpaceBar(
                      title: Text(
                        'Detail Tugas',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                        ),
                      ),
                      centerTitle: true,
                    ),
                    leading: IconButton(
                      icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
                      onPressed: () => context.pop(),
                    ),
                    actions: [
                      if (isCreator)
                        IconButton(
                          icon: const Icon(Icons.edit_rounded, color: Colors.white), 
                          onPressed: () => context.push('/tasks/edit', extra: task),
                        ),
                      if (isCreator)
                        IconButton(
                          icon: const Icon(Icons.delete_outline_rounded, color: Colors.white), 
                          onPressed: _deleteTask,
                        ),
                    ],
                  ),

                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 10.h, 20.w, 40.h),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _buildHeaderCard(task, isDark),
                          SizedBox(height: 24.h),
                          _buildInfoCard(task, isDark),
                          SizedBox(height: 32.h),
                          Text(
                            'Deskripsi Tugas', 
                            style: TextStyle(
                              fontSize: 16.sp, 
                              fontWeight: FontWeight.w900,
                              letterSpacing: -0.5,
                              color: isDark ? Colors.white : Colors.black87,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.all(20.w),
                            decoration: BoxDecoration(
                              color: isDark ? const Color(0xFF1E293B) : Colors.white,
                              borderRadius: BorderRadius.circular(24.r),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                                  blurRadius: 15,
                                  offset: const Offset(0, 5),
                                ),
                              ],
                              border: isDark ? Border.all(color: Colors.white.withOpacity(0.05)) : null,
                            ),
                            child: Text(
                              task.description,
                              style: TextStyle(
                                fontSize: 14.sp, 
                                height: 1.6, 
                                color: isDark ? Colors.grey[300] : Colors.grey[800],
                              ),
                            ),
                          ),
                          SizedBox(height: 40.h),
                          _buildActionButtons(task, isCreator, isAssignee),
                          SizedBox(height: 100.h),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeaderCard(TaskModel task, bool isDark) {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.4 : 0.1),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
        border: isDark ? Border.all(color: Colors.white.withOpacity(0.05)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _buildPriorityBadge(task.priority),
              const Spacer(),
              _buildStatusBadge(task.status),
            ],
          ),
          SizedBox(height: 20.h),
          Text(
            task.title,
            style: TextStyle(
              fontSize: 24.sp, 
              fontWeight: FontWeight.w900, 
              color: isDark ? Colors.white : Colors.black87,
              letterSpacing: -0.8,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              Icon(Icons.person_pin_circle_rounded, size: 14.sp, color: AppTheme.primaryColor),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  'Oleh ${task.creatorName} • ${DateFormat('dd MMM yyyy').format(task.createdAt)}',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey, fontWeight: FontWeight.w500),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(TaskModel task, bool isDark) {
    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(24.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
        border: isDark ? Border.all(color: Colors.white.withOpacity(0.05)) : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24.r),
        child: Column(
          children: [
            _buildInfoRow(
              Icons.assignment_ind_rounded, 
              'Penerima Tugas', 
              task.assigneeName, 
              isDark,
              AppTheme.primaryColor,
            ),
            Divider(color: (isDark ? Colors.white : Colors.black).withOpacity(0.05), height: 1),
            _buildInfoRow(
              Icons.event_available_rounded, 
              'Tenggat Waktu', 
              task.deadline != null ? DateFormat('EEEE, dd MMM yyyy').format(task.deadline!) : 'Tanpa Tenggat', 
              isDark,
              Colors.orange,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, bool isDark, Color iconColor) {
    return Padding(
      padding: EdgeInsets.all(20.w),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(14.r),
            ),
            child: Icon(icon, color: iconColor, size: 22.sp),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label, 
                  style: TextStyle(fontSize: 11.sp, color: Colors.grey, fontWeight: FontWeight.w600, letterSpacing: 0.5),
                ),
                SizedBox(height: 2.h),
                Text(
                  value, 
                  style: TextStyle(
                    fontSize: 15.sp, 
                    fontWeight: FontWeight.w800, 
                    color: isDark ? Colors.white : Colors.black87,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionButtons(TaskModel task, bool isCreator, bool isAssignee) {
    if (!isAssignee && !isCreator) return const SizedBox.shrink();

    final bool isDone = task.status == TaskStatus.done;

    if (isAssignee && !isDone) {
      return _buildGradientButton(
        'TANDAI SELESAI', 
        [const Color(0xFF10B981), const Color(0xFF34D399)], 
        () => _updateStatus(task, TaskStatus.done),
      );
    }

    if (isDone) {
      return _buildGradientButton(
        'BELUM SELESAI (BUKA KEMBALI)', 
        [const Color(0xFFF59E0B), const Color(0xFFFBBF24)], 
        () => _updateStatus(task, TaskStatus.todo),
      );
    }

    return const SizedBox.shrink();
  }

  Widget _buildGradientButton(String label, List<Color> colors, VoidCallback onTap) {
    return Container(
      width: double.infinity,
      height: 56.h,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: colors),
        borderRadius: BorderRadius.circular(18.r),
        boxShadow: [
          BoxShadow(
            color: colors[0].withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: onTap,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
        ),
        child: Text(label, style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w900, letterSpacing: -0.2)),
      ),
    );
  }

  Widget _buildPriorityBadge(TaskPriority priority) {
    Color color;
    String label;
    switch (priority) {
      case TaskPriority.high: color = Colors.red; label = 'PENTING'; break;
      case TaskPriority.medium: color = Colors.orange; label = 'SEDANG'; break;
      case TaskPriority.low: color = Colors.blue; label = 'RENDAH'; break;
    }
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1), 
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(label, style: TextStyle(color: color, fontSize: 11.sp, fontWeight: FontWeight.w900, letterSpacing: 1.0)),
    );
  }

  Widget _buildStatusBadge(TaskStatus status) {
    final isDone = status == TaskStatus.done;
    final color = isDone ? Colors.green : Colors.orange;
    final label = isDone ? 'Selesai' : 'Belum Selesai';

    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15), 
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8.w,
            height: 8.w,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: 8.w),
          Text(
            label.toUpperCase(), 
            style: TextStyle(color: color, fontSize: 11.sp, fontWeight: FontWeight.w900, letterSpacing: 0.5),
          ),
        ],
      ),
    );
  }
}
