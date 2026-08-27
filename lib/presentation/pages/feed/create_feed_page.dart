import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/feed_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/firebase_storage_service.dart';
import 'package:microfintech/presentation/widgets/loading_overlay.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/presentation/widgets/custom_network_image.dart';
import 'dart:io' as io;

class CreateFeedPage extends StatefulWidget {
  final String tenantId;
  final String currentMemberId;
  final String currentMemberName;
  final String? currentMemberPhoto;
  final String currentMemberRole;
  final FirestoreService firestoreService;
  final FeedModel? feedToEdit;

  const CreateFeedPage({
    Key? key,
    required this.tenantId,
    required this.currentMemberId,
    required this.currentMemberName,
    this.currentMemberPhoto,
    required this.currentMemberRole,
    required this.firestoreService,
    this.feedToEdit,
  }) : super(key: key);

  @override
  State<CreateFeedPage> createState() => _CreateFeedPageState();
}

class _CreateFeedPageState extends State<CreateFeedPage> {
  final TextEditingController _contentController = TextEditingController();
  final List<XFile> _selectedImages = [];
  final List<String> _existingImageUrls = []; // For editing
  final List<MemberModel> _taggedMembers = [];
  bool _isLoading = false;
  final ImagePicker _picker = ImagePicker();

  @override
  void initState() {
    super.initState();
    if (widget.feedToEdit != null) {
      _contentController.text = widget.feedToEdit!.content;
      _existingImageUrls.addAll(widget.feedToEdit!.imageUrls);
      
      // Load tagged members
      _loadTaggedMembers();
    }
    _retrieveLostData();
  }

  Future<void> _retrieveLostData() async {
    final LostDataResponse response = await _picker.retrieveLostData();
    if (response.isEmpty) return;
    if (response.files != null) {
      if (mounted) {
        setState(() {
          _selectedImages.addAll(response.files!);
        });
      }
    } else if (response.file != null) {
      if (mounted) {
        setState(() {
          _selectedImages.add(response.file!);
        });
      }
    }
  }

  Future<void> _loadTaggedMembers() async {
    if (widget.feedToEdit!.taggedMemberIds.isEmpty) return;

    // Ideally fetch specific members. For now, we'll wait for the user to open tag dialog 
    // OR we can fetch all members (which we do in tag dialog anyway) and filter.
    // Optimization: Just create placeholder MemberModels if we only need ID and Name.
    // CreateFeedPage uses MemberModel(id, name, ...)
    // But MemberModel requires many fields.
    // Let's try to fetch them from FirestoreService simply.
    // Since we don't have getMemberByIds, let's fetch list and filter (same as dialog).
    // This might be slow if many members.
    // Better strategy: construct minimal MemberModels since we mostly need ID and Name for display.
    
    // HOWEVER, MemberModel has required fields.
    // Let's check MemberModel again.
    
    // Plan B: Just use what we have in FeedModel (ids and names) to rebuild _taggedMembers
    // Assuming FeedModel.taggedMemberNames is parallel to taggedMemberIds.
    final ids = widget.feedToEdit!.taggedMemberIds;
    final names = widget.feedToEdit!.taggedMemberNames;
    
    if (ids.length == names.length) {
      for (int i=0; i<ids.length; i++) {
        // Construct minimal valid MemberModel
        // We put placeholders for required fields not available
        _taggedMembers.add(MemberModel(
            id: ids[i], 
            name: names[i], 
            tenantId: widget.tenantId, 
            joinedAt: DateTime.now(),
        ));
      }
      setState(() {});
    }
  }

  @override
  void dispose() {
    _contentController.dispose();
    super.dispose();
  }

  Future<void> _pickImages() async {
    final List<XFile> images = await _picker.pickMultiImage();
    if (images.isNotEmpty) {
      setState(() {
        _selectedImages.addAll(images);
      });
    }
  }

  void _removeSelectedImage(int index) {
    setState(() {
      _selectedImages.removeAt(index);
    });
  }

  void _removeExistingImage(int index) {
      setState(() {
        _existingImageUrls.removeAt(index);
      });
  }

  Future<void> _showTagDialog() async {
    // Ideally fetch members list first. For now, accessing FirestoreService to get stream/future.
    // Using a simpler approach: show dialog with FutureBuilder
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tag Anggota'),
        content: SizedBox(
          width: double.maxFinite,
          child: StreamBuilder<List<MemberModel>>(
            stream: widget.firestoreService.getMembersStream(widget.tenantId),
            builder: (context, snapshot) {
              if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
              
              final members = snapshot.data!;
              // Filter out self
              final otherMembers = members.where((m) => m.id != widget.currentMemberId).toList();

              return StatefulBuilder(
                builder: (context, setStateDialog) {
                  return ListView.builder(
                    shrinkWrap: true,
                    itemCount: otherMembers.length,
                    itemBuilder: (context, index) {
                      final member = otherMembers[index];
                      final isSelected = _taggedMembers.any((m) => m.id == member.id);

                      return CheckboxListTile(
                        title: Text(member.name),
                        value: isSelected,
                        onChanged: (bool? value) {
                          setStateDialog(() {
                            if (value == true) {
                              _taggedMembers.add(member);
                            } else {
                              _taggedMembers.removeWhere((m) => m.id == member.id);
                            }
                          });
                          // Also update parent state to refresh UI if needed
                          this.setState(() {});
                        },
                      );
                    },
                  );
                },
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Selesai'),
          ),
        ],
      ),
    );
  }

  Future<void> _postFeed() async {
    if (_contentController.text.trim().isEmpty && _selectedImages.isEmpty && _existingImageUrls.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Konten postingan tidak boleh kosong')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 1. Upload Images
      List<String> imageUrls = List.from(_existingImageUrls);
      
      if (_selectedImages.isNotEmpty) {
        final storageService = FirebaseStorageService(); 
        
        for (var image in _selectedImages) {
           final url = await storageService.uploadImage(
             image, 
             'tenants/${widget.tenantId}/public/feeds/${DateTime.now().millisecondsSinceEpoch}_${image.path.split('/').last}',
             metadata: {'uploaderId': widget.currentMemberId},
           );
           imageUrls.add(url);
        }
      }

      // 2. Create/Update FeedModel
      final isEditing = widget.feedToEdit != null;
      
      final feed = isEditing 
        ? widget.feedToEdit!.copyWith(
            content: _contentController.text.trim(),
            imageUrls: imageUrls,
            taggedMemberIds: _taggedMembers.map((m) => m.id).toList(),
            taggedMemberNames: _taggedMembers.map((m) => m.name).toList(),
            updatedAt: DateTime.now(),
          )
        : FeedModel(
            tenantId: widget.tenantId,
            content: _contentController.text.trim(),
            imageUrls: imageUrls,
            authorId: widget.currentMemberId,
            authorName: widget.currentMemberName,
            authorPhotoUrl: widget.currentMemberPhoto,
            authorRole: widget.currentMemberRole,
            taggedMemberIds: _taggedMembers.map((m) => m.id).toList(),
            taggedMemberNames: _taggedMembers.map((m) => m.name).toList(),
            createdAt: DateTime.now(),
          );

      // 3. Save to Firestore
      if (isEditing) {
         await widget.firestoreService.updateFeed(widget.tenantId, feed);
      } else {
         await widget.firestoreService.createFeed(widget.tenantId, feed);
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
           SnackBar(content: Text(isEditing ? 'Berhasil mengupdate!' : 'Berhasil memposting!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LoadingOverlay(
      isLoading: _isLoading,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.feedToEdit != null ? 'Edit Postingan' : 'Buat Postingan'),
          actions: [
            TextButton(
              onPressed: _postFeed,
              child: Text(
                widget.feedToEdit != null ? 'SIMPAN' : 'POSTING',
                style: TextStyle(
                  color: AppTheme.primaryColor,
                  fontWeight: FontWeight.bold,
                  fontSize: 14.sp,
                ),
              ),
            ),
          ],
        ),
        body: SingleChildScrollView(
          padding: EdgeInsets.all(16.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // User Info
              Row(
                children: [
                  CircleAvatar(
                    radius: 20.r,
                    child: widget.currentMemberPhoto != null
                        ? CustomNetworkImage(
                            imageUrl: widget.currentMemberPhoto!,
                            isCircle: true,
                          )
                        : const Icon(Icons.person),
                  ),
                  SizedBox(width: 12.w),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.currentMemberName,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16.sp,
                        ),
                      ),
                      Container(
                        padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryColor.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          widget.currentMemberRole.toUpperCase(),
                          style: TextStyle(
                            color: AppTheme.primaryColor,
                            fontSize: 10.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              SizedBox(height: 16.h),

              // Content Input
              TextField(
                controller: _contentController,
                maxLines: null,
                minLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Apa yang Anda pikirkan?',
                  border: InputBorder.none,
                ),
                style: TextStyle(fontSize: 16.sp),
              ),

              // Tagged Members Display
              if (_taggedMembers.isNotEmpty)
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 8.h),
                  child: Wrap(
                    spacing: 8.w,
                    children: _taggedMembers.map((member) {
                      return Chip(
                        label: Text(member.name, style: TextStyle(fontSize: 12.sp)),
                        onDeleted: () {
                          setState(() {
                            _taggedMembers.remove(member);
                          });
                        },
                      );
                    }).toList(),
                  ),
                ),

              SizedBox(height: 16.h),

              // Image Preview
              if (_selectedImages.isNotEmpty || _existingImageUrls.isNotEmpty)
                SizedBox(
                  height: 100.h,
                  child: ListView.builder(
                    scrollDirection: Axis.horizontal,
                    itemCount: _selectedImages.length + _existingImageUrls.length,
                    itemBuilder: (context, index) {
                      if (index < _existingImageUrls.length) {
                        // Existing Image
                        return Stack(
                          children: [
                            CustomNetworkImage(
                              imageUrl: _existingImageUrls[index],
                              width: 100.w,
                              height: 100.h,
                              borderRadius: 8.r,
                            ),
                            Positioned(
                              right: 4.w,
                              top: 4.h,
                              child: GestureDetector(
                                onTap: () => _removeExistingImage(index),
                                child: Container(
                                  padding: EdgeInsets.all(4.w),
                                  decoration: const BoxDecoration(
                                    color: Colors.black54,
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.close, color: Colors.white, size: 16.sp),
                                ),
                              ),
                            ),
                          ],
                        );
                      }
                      
                      // Selected Local Image
                      final localIndex = index - _existingImageUrls.length;
                      return Stack(
                        children: [
                            Container(
                              margin: EdgeInsets.only(right: 8.w),
                              width: 100.w,
                              height: 100.h,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8.r),
                                image: DecorationImage(
                                  image: kIsWeb 
                                      ? NetworkImage(_selectedImages[localIndex].path) as ImageProvider
                                      : FileImage(io.File(_selectedImages[localIndex].path)),
                                  fit: BoxFit.cover,
                                ),
                              ),
                            ),
                          Positioned(
                            right: 4.w,
                            top: 4.h,
                            child: GestureDetector(
                              onTap: () => _removeSelectedImage(localIndex),
                              child: Container(
                                padding: EdgeInsets.all(4.w),
                                decoration: const BoxDecoration(
                                  color: Colors.black54,
                                  shape: BoxShape.circle,
                                ),
                                child: Icon(Icons.close, color: Colors.white, size: 16.sp),
                              ),
                            ),
                          ),
                        ],
                      );
                    },
                  ),
                ),

              SizedBox(height: 24.h),
              Divider(color: Colors.grey[200]),

              // Action Buttons
              ListTile(
                leading: const Icon(Icons.photo_library, color: Colors.green),
                title: const Text('Foto/Video'),
                onTap: _pickImages,
              ),
              ListTile(
                leading: const Icon(Icons.person_add, color: Colors.blue),
                title: const Text('Tandai Orang'),
                onTap: _showTagDialog,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
