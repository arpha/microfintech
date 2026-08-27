import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/comment_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:timeago/timeago.dart' as timeago;

class CommentBottomSheet extends StatefulWidget {
  final String tenantId;
  final String feedId;
  final String currentMemberId;
  final String currentMemberName;
  final String? currentMemberPhoto;
  final String currentMemberRole;
  final FirestoreService firestoreService;

  const CommentBottomSheet({
    Key? key,
    required this.tenantId,
    required this.feedId,
    required this.currentMemberId,
    required this.currentMemberName,
    this.currentMemberPhoto,
    required this.currentMemberRole,
    required this.firestoreService,
  }) : super(key: key);

  @override
  State<CommentBottomSheet> createState() => _CommentBottomSheetState();
}

class _CommentBottomSheetState extends State<CommentBottomSheet> {
  final TextEditingController _textController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  bool _isSending = false;
  bool _showStickers = false;

  // Temporary list of sticker assets (placeholders)
  final List<String> _stickers = [
    'assets/images/stickers/thumb_up.png',
    'assets/images/stickers/heart.png', 
    'assets/images/stickers/laugh.png',
    'assets/images/stickers/sad.png',
    'assets/images/stickers/wow.png',
    'assets/images/stickers/angry.png',
  ];

  @override
  void dispose() {
    _textController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _sendComment({String? content, String? stickerUrl}) async {
    if ((content == null || content.trim().isEmpty) && stickerUrl == null) return;

    setState(() => _isSending = true);

    try {
      final comment = CommentModel(
        feedId: widget.feedId,
        authorId: widget.currentMemberId,
        authorName: widget.currentMemberName,
        authorPhotoUrl: widget.currentMemberPhoto,
        authorRole: widget.currentMemberRole,
        content: content ?? '',
        stickerUrl: stickerUrl,
        createdAt: DateTime.now(),
      );

      await widget.firestoreService.addComment(widget.tenantId, widget.feedId, comment);
      
      _textController.clear();
      if (_showStickers) setState(() => _showStickers = false);
      
      // Scroll to top to see new comment (since we reverse list or order by new)
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gagal mengirim komentar: $e')),
      );
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      height: MediaQuery.of(context).size.height * 0.8,
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: Column(
        children: [
          // Handle Bar
          Center(
            child: Container(
              margin: EdgeInsets.only(top: 12.h, bottom: 8.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
          ),
          
          // Header
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Komentar',
                  style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          
          Divider(height: 1, color: Colors.grey[200]),

          // Comment List
          Expanded(
            child: StreamBuilder<List<CommentModel>>(
              stream: widget.firestoreService.getCommentsStream(widget.tenantId, widget.feedId),
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return Center(child: Text('Error: ${snapshot.error}'));
                }

                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final comments = snapshot.data ?? [];

                if (comments.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.chat_bubble_outline, size: 48.sp, color: Colors.grey[300]),
                        SizedBox(height: 16.h),
                        Text(
                          'Belum ada komentar',
                          style: TextStyle(color: Colors.grey[500]),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  controller: _scrollController,
                  padding: EdgeInsets.all(16.w),
                  itemCount: comments.length,
                  itemBuilder: (context, index) {
                    final comment = comments[index]; // Note: Stream is ordered desc, but typical chat is asc. 
                    // However, FB style comments usually show newest at bottom or top depending on sorting preference. 
                    // Let's assume standard feed style: Newest at bottom? No, usually Newest at top or threaded.
                    // Implementation Plan said "Standard FB style". Let's stick to descending from Firestore 
                    // and just render. If we want newest at bottom (chat style), we need to reverse.
                    // Let's keep desc (newest at top) for feed comments usually.
                    
                    return InkWell(
                      onLongPress: comment.authorId == widget.currentMemberId 
                          ? () => _showDeleteConfirm(context, comment.id)
                          : null,
                      child: Padding(
                        padding: EdgeInsets.only(bottom: 16.h),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            CircleAvatar(
                              radius: 16.r,
                              backgroundColor: Colors.grey[200],
                              backgroundImage: comment.authorPhotoUrl != null
                                  ? NetworkImage(comment.authorPhotoUrl!)
                                  : null,
                              child: comment.authorPhotoUrl == null
                                  ? Icon(Icons.person, color: Colors.grey, size: 16.sp)
                                  : null,
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Container(
                                    padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                                    decoration: BoxDecoration(
                                      color: isDark ? Colors.grey[800] : Colors.grey[100],
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          comment.authorName,
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13.sp,
                                          ),
                                        ),
                                        if (comment.content.isNotEmpty)
                                          Text(
                                            comment.content,
                                            style: TextStyle(fontSize: 14.sp),
                                          ),
                                      ],
                                    ),
                                  ),
                                  if (comment.isSticker)
                                    Padding(
                                      padding: EdgeInsets.only(top: 4.h),
                                      child: Image.asset( // Assuming local assets for now as per plan "asset sticker"
                                        comment.stickerUrl!,
                                        height: 80.h,
                                        errorBuilder: (_,__,___) => const Icon(Icons.broken_image),
                                      ),
                                    ),
                                  Padding(
                                    padding: EdgeInsets.only(left: 4.w, top: 4.h),
                                    child: Text(
                                      timeago.format(comment.createdAt, locale: 'id'),
                                      style: TextStyle(
                                        color: Colors.grey[500],
                                        fontSize: 11.sp,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
          
          // Sticker Picker
          if (_showStickers)
            Container(
              height: 200.h,
              color: isDark ? Colors.grey[850] : Colors.grey[100],
              child: GridView.builder(
                padding: EdgeInsets.all(16.w),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 16,
                  mainAxisSpacing: 16,
                ),
                itemCount: _stickers.length,
                itemBuilder: (context, index) {
                  return GestureDetector(
                    onTap: () => _sendComment(stickerUrl: _stickers[index]),
                    child: Image.asset(_stickers[index]), // Placeholder assets
                  );
                },
              ),
            ),

          // Input Area
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  offset: const Offset(0, -2),
                  blurRadius: 10,
                ),
              ],
            ),
            child: Row(
              children: [
                IconButton(
                  icon: Icon(
                    _showStickers ? Icons.keyboard : Icons.emoji_emotions_outlined,
                    color: AppTheme.primaryColor,
                  ),
                  onPressed: () {
                    setState(() {
                      _showStickers = !_showStickers; 
                      if (_showStickers) FocusScope.of(context).unfocus();
                    });
                  },
                ),
                Expanded(
                  child: TextField(
                    controller: _textController,
                    decoration: InputDecoration(
                      hintText: 'Tulis komentar...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(24.r),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: isDark ? Colors.grey[800] : Colors.grey[100],
                      contentPadding: EdgeInsets.symmetric(horizontal: 16.w),
                    ),
                    onTap: () {
                      if (_showStickers) setState(() => _showStickers = false);
                    },
                    textCapitalization: TextCapitalization.sentences,
                  ),
                ),
                IconButton(
                  icon: _isSending 
                      ? SizedBox(width: 20.w, height: 20.w, child: const CircularProgressIndicator(strokeWidth: 2))
                      : Icon(Icons.send, color: AppTheme.primaryColor),
                  onPressed: _isSending ? null : () => _sendComment(content: _textController.text),
                ),
              ],
            ),
          ),
          SizedBox(height: MediaQuery.of(context).viewInsets.bottom),
        ],
      ),
    );
  }

  void _showDeleteConfirm(BuildContext context, String commentId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Hapus Komentar'),
        content: const Text('Apakah Anda yakin ingin menghapus komentar ini?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await widget.firestoreService.deleteComment(widget.tenantId, widget.feedId, commentId);
            },
            child: const Text('Hapus', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
