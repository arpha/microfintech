import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/feed_model.dart';
import 'package:microfintech/presentation/pages/feed/create_feed_page.dart';
import 'package:microfintech/presentation/pages/feed/pending_feeds_page.dart';
import 'package:microfintech/presentation/pages/feed/widgets/comment_bottom_sheet.dart';
import 'package:microfintech/presentation/pages/feed/widgets/feed_item_card.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';

class FeedPage extends StatefulWidget {
  final String tenantId;
  final String memberId; // Current user's member ID
  final RoleService roleService;

  const FeedPage({
    Key? key,
    required this.tenantId,
    required this.memberId,
    required this.roleService,
  }) : super(key: key);

  @override
  State<FeedPage> createState() => _FeedPageState();
}

class _FeedPageState extends State<FeedPage> {
  final FirestoreService _firestoreService = FirestoreService();
  String? _memberName;
  String? _memberPhoto;
  String _memberRole = 'anggota';
  String? _tenantName;
  int _pendingFeedsCount = 0;
  bool _isInit = true;

  @override
  void initState() {
    super.initState();
    _fetchMemberInfo();
  }

  Future<void> _fetchMemberInfo() async {
    try {
      final member = await _firestoreService.getMember(widget.tenantId, widget.memberId);
      final tenant = await _firestoreService.getTenant(widget.tenantId);
      
      if (mounted) {
        setState(() {
          if (member != null) {
            _memberName = member.name;
            _memberPhoto = member.photoUrl;
          }
          _memberRole = widget.roleService.currentUser?.roleName ?? 'Anggota';
          _tenantName = tenant?.name;
        });

        if (widget.roleService.isKetua && _isInit) {
          _isInit = false;
          _firestoreService.getPendingFeedsStream(widget.tenantId).listen((feeds) {
            if (mounted) {
              setState(() {
                _pendingFeedsCount = feeds.length;
              });
            }
          });
        }
      }
    } catch (e) {
      debugPrint('Error fetching info: $e');
    }
  }

  void _navigateToCreateFeed() {
    if (_memberName == null) return; // Wait for info

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateFeedPage(
          tenantId: widget.tenantId,
          currentMemberId: widget.memberId,
          currentMemberName: _memberName!,
          currentMemberPhoto: _memberPhoto,
          currentMemberRole: _memberRole,
          firestoreService: _firestoreService,
        ),
      ),
    );
  }

  void _navigateToPendingFeeds() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PendingFeedsPage(
          tenantId: widget.tenantId,
          roleService: widget.roleService,
        ),
      ),
    );
  }

  void _showComments(FeedModel feed) {
    if (_memberName == null) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
        child: CommentBottomSheet(
          tenantId: widget.tenantId,
          feedId: feed.id,
          currentMemberId: widget.memberId,
          currentMemberName: _memberName!,
          currentMemberPhoto: _memberPhoto,
          currentMemberRole: _memberRole,
          firestoreService: _firestoreService,
        ),
      ),
    );
  }

  void _navigateToEditFeed(FeedModel feed) {
    if (_memberName == null) return;

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => CreateFeedPage(
          tenantId: widget.tenantId,
          currentMemberId: widget.memberId,
          currentMemberName: _memberName!,
          currentMemberPhoto: _memberPhoto,
          currentMemberRole: _memberRole,
          firestoreService: _firestoreService,
          feedToEdit: feed,
        ),
      ),
    );
  }

  void _confirmDeleteFeed(FeedModel feed) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Postingan'),
        content: const Text('Apakah Anda yakin ingin menghapus postingan ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              try {
                await _firestoreService.deleteFeed(widget.tenantId, feed.id);
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Postingan berhasil dihapus')),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('Gagal menghapus: $e')),
                  );
                }
              }
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  void _showLikers(FeedModel feed) {
    if (feed.likedByMemberIds.isEmpty) return;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Disukai oleh (${feed.likeCount})', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: FutureBuilder<List<String>>(
            future: _fetchLikerNames(feed.likedByMemberIds),
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              
              final names = snapshot.data!;
              return ListView.separated(
                shrinkWrap: true,
                itemCount: names.length,
                separatorBuilder: (context, index) => Divider(height: 1),
                itemBuilder: (context, index) {
                  return ListTile(
                    leading: CircleAvatar(
                      backgroundColor: Colors.grey[200],
                      child: Icon(Icons.person, color: Colors.grey),
                      radius: 16.r,
                    ),
                    title: Text(names[index], style: TextStyle(fontSize: 14.sp)),
                    contentPadding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 0),
                    dense: true,
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Tutup'),
          ),
        ],
      ),
    );
  }

  Future<List<String>> _fetchLikerNames(List<String> memberIds) async {
    List<String> names = [];
    for (var id in memberIds) {
      final member = await _firestoreService.getMember(widget.tenantId, id);
      if (member != null) {
        names.add(member.name);
      } else {
        names.add('Anggota (ID: ${id.substring(0, 6)}...)');
      }
    }
    return names;
  }

  @override
  Widget build(BuildContext context) {
    // Everyone can create posts now
    final canCreatePost = true;
    final isKetua = widget.roleService.isKetua;

    return Scaffold(
      backgroundColor: Theme.of(context).brightness == Brightness.dark 
          ? AppTheme.darkBackground 
          : const Color(0xFFF8FAFC),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          SliverAppBar(
            expandedHeight: 100.h,
            floating: true,
            pinned: true,
            stretch: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              centerTitle: true,
              title: Text(
                'Kebersamaan Anggota',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 18.sp,
                ),
              ),
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
              ),
            ),
            actions: [
              if (isKetua)
                Stack(
                  alignment: Alignment.center,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.admin_panel_settings_outlined, color: Colors.white),
                      onPressed: _navigateToPendingFeeds,
                      tooltip: 'Moderasi Postingan',
                    ),
                    if (_pendingFeedsCount > 0)
                      Positioned(
                        right: 8.w,
                        top: 8.h,
                        child: Container(
                          padding: EdgeInsets.all(4.w),
                          decoration: const BoxDecoration(
                            color: Colors.red,
                            shape: BoxShape.circle,
                          ),
                          constraints: BoxConstraints(
                            minWidth: 16.w,
                            minHeight: 16.h,
                          ),
                          child: Text(
                            '$_pendingFeedsCount',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 10.sp,
                              fontWeight: FontWeight.bold,
                            ),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                  ],
                ),
            ],
          ),

          // Create Post Section
          if (canCreatePost)
            SliverToBoxAdapter(
              child: Container(
                margin: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 8.h),
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        _memberPhoto != null
                            ? CustomNetworkImage(
                                imageUrl: _memberPhoto!,
                                isCircle: true,
                              )
                            : Icon(Icons.person, color: Colors.grey, size: 24.sp),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: GestureDetector(
                            onTap: _navigateToCreateFeed,
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                              decoration: BoxDecoration(
                                color: Theme.of(context).brightness == Brightness.dark
                                    ? Colors.white.withOpacity(0.05)
                                    : const Color(0xFFF1F5F9),
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                              child: Text(
                                'Apa yang ingin Anda bagikan?',
                                style: TextStyle(
                                  color: Colors.grey[500], 
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),
                    const Divider(height: 1),
                    SizedBox(height: 12.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _buildHeaderAction(
                          icon: Icons.photo_library_rounded,
                          label: 'Foto/Video',
                          color: Colors.green,
                          onTap: _navigateToCreateFeed,
                        ),
                        Container(width: 1, height: 20.h, color: Colors.grey[300]),
                        _buildHeaderAction(
                          icon: Icons.person_add_rounded,
                          label: 'Tag Warga',
                          color: Colors.blue,
                          onTap: _navigateToCreateFeed,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),

          // Feed List
          StreamBuilder<List<FeedModel>>(
            stream: _firestoreService.getFeedsStream(widget.tenantId, currentMemberId: widget.memberId),
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return SliverFillRemaining(
                  child: Center(child: Text('Terjadi kesalahan: ${snapshot.error}')),
                );
              }

              if (snapshot.connectionState == ConnectionState.waiting) {
                return const SliverFillRemaining(
                  child: Center(child: CircularProgressIndicator()),
                );
              }

              final feeds = snapshot.data ?? [];

              if (feeds.isEmpty) {
                return SliverFillRemaining(
                  child: Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.feed_outlined, size: 60.sp, color: Colors.grey[300]),
                        SizedBox(height: 16.h),
                        Text(
                          'Belum ada kabar terbaru',
                          style: TextStyle(color: Colors.grey[500], fontSize: 16.sp),
                        ),
                      ],
                    ),
                  ),
                );
              }

              return SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final feed = feeds[index];
                    return FeedItemCard(
                      feed: feed,
                      currentMemberId: widget.memberId,
                      onLike: () {
                        final isLiked = feed.likedByMemberIds.contains(widget.memberId);
                        _firestoreService.toggleFeedLike(
                          widget.tenantId, 
                          feed.id, 
                          widget.memberId, 
                          isLiked
                        );
                      },
                      onComment: () => _showComments(feed),
                      onTagClick: (tagId) {
                        // TODO: Navigate to member profile if needed
                      },
                      onEdit: () => _navigateToEditFeed(feed),
                      onDelete: () => _confirmDeleteFeed(feed),
                      onViewLikers: () => _showLikers(feed),
                    );
                  },
                  childCount: feeds.length,
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderAction({
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8.r),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        child: Row(
          children: [
            Icon(icon, color: color, size: 20.sp),
            SizedBox(width: 8.w),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
