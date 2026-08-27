import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:timeago/timeago.dart' as timeago;
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/feed_model.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'package:microfintech/presentation/pages/marketplace/widgets/image_gallery_viewer.dart';

class FeedItemCard extends StatelessWidget {
  final FeedModel feed;
  final String currentMemberId;
  final VoidCallback onLike;
  final VoidCallback onComment;
  final Function(String) onTagClick;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onViewLikers;

  const FeedItemCard({
    Key? key,
    required this.feed,
    required this.currentMemberId,
    required this.onLike,
    required this.onComment,
    required this.onTagClick,
    this.onEdit,
    this.onDelete,
    this.onViewLikers,
  }) : super(key: key);

  bool get isLiked => feed.likedByMemberIds.contains(currentMemberId);

  @override
  Widget build(BuildContext context) {
    timeago.setLocaleMessages('id', timeago.IdMessages());

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
      decoration: BoxDecoration(
        color: Theme.of(context).cardColor,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(20.r),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildHeader(context),
            _buildContent(context),
            if (feed.imageUrls.isNotEmpty) _buildImages(context),
            _buildStats(context),
            const Divider(height: 1),
            _buildActions(context),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    bool isAuthor = feed.authorId == currentMemberId;
    
    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: AppTheme.primaryColor.withOpacity(0.1),
                width: 2,
              ),
            ),
              child: feed.authorPhotoUrl != null
                  ? CustomNetworkImage(
                      imageUrl: feed.authorPhotoUrl!,
                      isCircle: true,
                    )
                  : Icon(Icons.person, color: Colors.grey[400], size: 24.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        feed.authorName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 15.sp,
                          letterSpacing: -0.2,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (feed.authorRole.toLowerCase() == 'ketua')
                      Container(
                        margin: EdgeInsets.only(left: 8.w),
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [AppTheme.primaryColor, AppTheme.secondaryColor],
                          ),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Text(
                          'Ketua',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 9.sp,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(height: 2.h),
                Row(
                  children: [
                    if (feed.status == 'pending') ...[
                      Flexible(
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: Colors.orange.withAlpha(25),
                            borderRadius: BorderRadius.circular(4.r),
                            border: Border.all(color: Colors.orange.withAlpha(50)),
                          ),
                          child: Text(
                            'MENUNGGU PERSETUJUAN',
                            style: TextStyle(
                              color: Colors.orange[700],
                              fontSize: 8.sp,
                              fontWeight: FontWeight.w800,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                    ],
                    Icon(Icons.public_rounded, size: 10.sp, color: Colors.grey[400]),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: Text(
                        timeago.format(feed.createdAt, locale: 'id'),
                        style: TextStyle(
                          color: Colors.grey[500],
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (isAuthor) 
            PopupMenuButton<String>(
              icon: Icon(Icons.more_horiz_rounded, color: Colors.grey[400]),
              itemBuilder: (BuildContext context) => <PopupMenuEntry<String>>[
                const PopupMenuItem<String>(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_rounded, size: 18),
                      SizedBox(width: 8),
                      Text('Edit Postingan'),
                    ],
                  ),
                ),
                const PopupMenuItem<String>(
                  value: 'delete',
                  child: Row(
                    children: [
                      Icon(Icons.delete_outline_rounded, color: Colors.red, size: 18),
                      SizedBox(width: 8),
                      Text('Hapus Postingan', style: TextStyle(color: Colors.red)),
                    ],
                  ),
                ),
              ],
              onSelected: (value) {
                if (value == 'edit') onEdit?.call();
                if (value == 'delete') onDelete?.call();
              },
            ),
        ],
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (feed.content.isNotEmpty)
            Text(
              feed.content,
              style: TextStyle(
                fontSize: 14.sp, 
                height: 1.5,
                color: Theme.of(context).brightness == Brightness.dark 
                    ? Colors.white.withOpacity(0.9) 
                    : Colors.black87,
              ),
            ),
          
          if (feed.taggedMemberIds.isNotEmpty) ...[
            SizedBox(height: 12.h),
            GestureDetector(
              onTap: () => _showTaggedMembersDialog(context),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: AppTheme.primaryColor.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.people_alt_rounded, size: 14.sp, color: AppTheme.primaryColor),
                    SizedBox(width: 6.w),
                    Flexible(
                      child: RichText(
                        overflow: TextOverflow.ellipsis,
                        text: TextSpan(
                          style: TextStyle(color: Colors.grey[600], fontSize: 12.sp),
                          children: [
                            const TextSpan(text: 'Bersama '),
                            TextSpan(
                              text: _getTaggedText(),
                              style: TextStyle(
                                fontWeight: FontWeight.bold, 
                                color: AppTheme.primaryColor,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  String _getTaggedText() {
    // If we have names, use them
    if (feed.taggedMemberNames.isNotEmpty) {
      if (feed.taggedMemberNames.length == 1) {
        return feed.taggedMemberNames.first;
      } else if (feed.taggedMemberNames.length == 2) {
        return '${feed.taggedMemberNames[0]} dan ${feed.taggedMemberNames[1]}';
      } else {
        return '${feed.taggedMemberNames[0]}, ${feed.taggedMemberNames[1]} dan ${feed.taggedMemberNames.length - 2} lainnya';
      }
    } 
    
    // Fallback to count if names not saved (legacy posts)
    return '${feed.taggedMemberIds.length} orang';
  }

  void _showTaggedMembersDialog(BuildContext context) {
    if (feed.taggedMemberNames.isEmpty) return; // Nothing to show for legacy posts with no names

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Bersama (${feed.taggedMemberNames.length})', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView.separated(
            shrinkWrap: true,
            itemCount: feed.taggedMemberNames.length,
            separatorBuilder: (context, index) => Divider(height: 1),
            itemBuilder: (context, index) {
              return ListTile(
                leading: CircleAvatar(
                  backgroundColor: Colors.grey[200],
                  child: Icon(Icons.person, color: Colors.grey), // Placeholder as we don't have photos for tags yet
                  radius: 16.r,
                ),
                title: Text(feed.taggedMemberNames[index], style: TextStyle(fontSize: 14.sp)),
                contentPadding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 0),
                dense: true,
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


  Widget _buildImages(BuildContext context) {
    if (feed.imageUrls.isEmpty) return const SizedBox.shrink();

    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ImageGalleryViewer(
              imageUrls: feed.imageUrls,
              productId: feed.id, // Using feed ID as product ID for Hero tag
            ),
          ),
        );
      },
      child: feed.imageUrls.length == 1
          ? CustomNetworkImage(
              imageUrl: feed.imageUrls.first,
              width: double.infinity,
              height: 300.h,
              fit: BoxFit.cover,
              placeholder: Container(
                color: Colors.grey[200],
                height: 300.h,
              ),
            )
          : SizedBox(
              height: 300.h,
              child: GridView.builder(
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 2,
                  mainAxisSpacing: 2,
                ),
                itemCount: feed.imageUrls.length > 4 ? 4 : feed.imageUrls.length,
                itemBuilder: (context, index) {
                  if (index == 3 && feed.imageUrls.length > 4) {
                    return Stack(
                      fit: StackFit.expand,
                      children: [
                        CustomNetworkImage(
                          imageUrl: feed.imageUrls[index],
                          fit: BoxFit.cover,
                        ),
                        Container(
                          color: Colors.black54,
                          alignment: Alignment.center,
                          child: Text(
                            '+${feed.imageUrls.length - 4}',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    );
                  }
                  return CustomNetworkImage(
                    imageUrl: feed.imageUrls[index],
                    fit: BoxFit.cover,
                  );
                },
              ),
            ),
    );
  }

  Widget _buildStats(BuildContext context) {
    if (feed.status == 'pending') return const SizedBox.shrink();
    if (feed.likeCount == 0 && feed.commentCount == 0) return const SizedBox.shrink();

    return Padding(
      padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
      child: Row(
        children: [
          if (feed.likeCount > 0) ...[
            GestureDetector(
              onTap: onViewLikers,
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
                child: Row(
                  children: [
                    Stack(
                      children: [
                        Container(
                          padding: EdgeInsets.all(3.w),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [Colors.blue[400]!, Colors.blue[700]!],
                            ),
                            shape: BoxShape.circle,
                            border: Border.all(color: Theme.of(context).cardColor, width: 1.5),
                          ),
                          child: Icon(Icons.thumb_up_rounded, color: Colors.white, size: 10.sp),
                        ),
                      ],
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      '${feed.likeCount}',
                      style: TextStyle(
                        color: Colors.grey[500], 
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
          const Spacer(),
          if (feed.commentCount > 0)
            Text(
              '${feed.commentCount} komentar',
              style: TextStyle(
                color: Colors.grey[500], 
                fontSize: 12.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildActions(BuildContext context) {
    if (feed.status == 'pending') return const SizedBox.shrink();
    
    return Container(
      padding: EdgeInsets.symmetric(vertical: 4.h, horizontal: 8.w),
      child: Row(
        children: [
          _buildActionButton(
            context,
            icon: isLiked ? Icons.thumb_up_rounded : Icons.thumb_up_off_alt_rounded,
            label: 'Suka',
            color: isLiked ? AppTheme.primaryColor : Colors.grey[600]!,
            onTap: onLike,
            isActive: isLiked,
          ),
          _buildActionButton(
            context,
            icon: Icons.chat_bubble_outline_rounded,
            label: 'Komentar',
            color: Colors.grey[600]!,
            onTap: onComment,
          ),
        ],
      ),
    );
  }

  Widget _buildActionButton(
    BuildContext context, {
    required IconData icon,
    required String label,
    required Color color,
    required VoidCallback onTap,
    bool isActive = false,
  }) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12.r),
          child: Padding(
            padding: EdgeInsets.symmetric(vertical: 10.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 200),
                  transitionBuilder: (child, animation) => ScaleTransition(scale: animation, child: child),
                  child: Icon(
                    icon,
                    key: ValueKey(isActive),
                    color: color,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  label,
                  style: TextStyle(
                    color: color,
                    fontSize: 13.sp,
                    fontWeight: isActive ? FontWeight.w700 : FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
