import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/feed_model.dart';
import 'package:microfintech/presentation/pages/feed/widgets/feed_item_card.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';

class PendingFeedsPage extends StatefulWidget {
  final String tenantId;
  final RoleService roleService;

  const PendingFeedsPage({
    Key? key,
    required this.tenantId,
    required this.roleService,
  }) : super(key: key);

  @override
  State<PendingFeedsPage> createState() => _PendingFeedsPageState();
}

class _PendingFeedsPageState extends State<PendingFeedsPage> {
  final FirestoreService _firestoreService = FirestoreService();

  Future<void> _approveFeed(FeedModel feed) async {
    try {
      await _firestoreService.approveFeed(widget.tenantId, feed.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Postingan disetujui')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyetujui: $e')),
        );
      }
    }
  }

  Future<void> _rejectFeed(FeedModel feed) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tolak Postingan'),
        content: const Text('Apakah Anda yakin ingin menolak postingan ini? Postingan akan disembunyikan dari daftar moderasi.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Tolak', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await _firestoreService.rejectFeed(widget.tenantId, feed.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Postingan ditolak')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Gagal menolak: $e')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark 
          ? AppTheme.darkBackground 
          : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: const Text('Moderasi Postingan'),
        centerTitle: true,
      ),
      body: StreamBuilder<List<FeedModel>>(
        stream: _firestoreService.getPendingFeedsStream(widget.tenantId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return Center(child: Text('Terjadi kesalahan: ${snapshot.error}'));
          }

          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final feeds = snapshot.data ?? [];

          if (feeds.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline_rounded, size: 60.sp, color: Colors.green.withOpacity(0.3)),
                  SizedBox(height: 16.h),
                  Text(
                    'Semua beres! Tidak ada postingan tertunda.',
                    style: TextStyle(color: Colors.grey[500], fontSize: 16.sp),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.symmetric(vertical: 16.h),
            itemCount: feeds.length,
            itemBuilder: (context, index) {
              final feed = feeds[index];
              return Column(
                children: [
                  FeedItemCard(
                    feed: feed,
                    currentMemberId: '', // We don't need interactions here
                    onLike: () {},
                    onComment: () {},
                    onTagClick: (_) {},
                  ),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _rejectFeed(feed),
                            icon: const Icon(Icons.close, color: Colors.red),
                            label: const Text('TOLAK', style: TextStyle(color: Colors.red)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red.withOpacity(0.1),
                              elevation: 0,
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton.icon(
                            onPressed: () => _approveFeed(feed),
                            icon: const Icon(Icons.check, color: Colors.white),
                            label: const Text('SETUJUI', style: TextStyle(color: Colors.white)),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green,
                              elevation: 2,
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 24.h),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
