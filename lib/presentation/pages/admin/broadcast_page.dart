import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dart:ui' as image_filter;
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:microfintech/data/models/broadcast_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/storage_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:microfintech/presentation/widgets/attachment_viewer.dart';
import 'package:microfintech/services/ad_service.dart';
import 'package:go_router/go_router.dart';
import 'package:share_plus/share_plus.dart';
import 'package:microfintech/app_config.dart';
import 'package:microfintech/app/theme.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:io' as io;

class BroadcastPage extends StatefulWidget {
  const BroadcastPage({super.key});

  @override
  State<BroadcastPage> createState() => _BroadcastPageState();
}

class _BroadcastPageState extends State<BroadcastPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final _firestoreService = FirestoreService();
  final _storageService = StorageService();
  
  // Form State
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _bodyController = TextEditingController();
  String _targetRole = 'all';
  
  // File State
  PlatformFile? _selectedFile;
  bool _isUploading = false;
  
  @override
  void initState() {
    super.initState();
    final canCreate = UserService.instance.currentUser?.isKetua ?? false;
    _tabController = TabController(length: canCreate ? 2 : 1, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      FilePickerResult? result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'pdf'],
      );

      if (result != null) {
        final file = result.files.first;
        // Validate size (e.g., max 5MB)
        if (file.size > 5 * 1024 * 1024) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Ukuran file maksimal 5MB')),
            );
          }
          return;
        }

        setState(() {
          _selectedFile = file;
        });
      }
    } catch (e) {
      print('Error picking file: $e');
    }
  }

  Future<void> _sendBroadcast() async {
    if (!_formKey.currentState!.validate()) return;

    // Broadcast creation is now free and unlimited for all groups

    setState(() => _isUploading = true);

    try {
      final tenantId = TenantService.instance.currentTenantId!;
      final user = UserService.instance.currentUser!;

      String? attachmentUrl;
      String? attachmentType;

      // Upload File if selected
      if (_selectedFile != null) {
        final ext = _selectedFile!.extension?.toLowerCase();
        attachmentType = (ext == 'pdf') ? 'pdf' : 'image';
        
        // Upload to specific folder for broadcasts as per User request
        final path = 'tenants/$tenantId/public/broadcasts/${DateTime.now().millisecondsSinceEpoch}_${_selectedFile!.name}';
        
        // Handle Web vs Mobile file
        if (kIsWeb && _selectedFile!.bytes != null) {
           attachmentUrl = await _storageService.uploadFile(
             destination: path, 
             bytes: _selectedFile!.bytes,
             metadata: {'uploaderId': user.id},
           );
        } else if (_selectedFile!.path != null) {
           attachmentUrl = await _storageService.uploadFile(
             destination: path, 
             xFile: XFile(_selectedFile!.path!),
             metadata: {'uploaderId': user.id},
           );
        }
      }

      final broadcast = BroadcastModel(
        title: _titleController.text,
        body: _bodyController.text,
        senderId: user.id,
        senderName: user.name,
        targetRole: _targetRole,
        attachmentUrl: attachmentUrl,
        attachmentType: attachmentType,
        createdAt: DateTime.now(),
      );

      await _firestoreService.createBroadcast(tenantId, broadcast);

      // Show Interstitial Ad (Monetization)
      await AdService.instance.showInterstitialAd();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Informasi berhasil dikirim!')),
        );
        _resetForm();
        _tabController.animateTo(1); // Switch to history
        setState(() {}); // Refresh quota UI
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isUploading = false);
    }
  }

  void _resetForm() {
    _titleController.clear();
    _bodyController.clear();
    setState(() {
      _targetRole = 'all';
      _selectedFile = null;
    });
  }

  void _shareBroadcast(BroadcastModel broadcast) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    
    String message = '📢 *PENGUMUMAN*\n';
    message += '${broadcast.title}\n';
    message += '🗓 ${dateFormat.format(broadcast.createdAt)}\n\n';
    message += '${broadcast.body}\n';
    
    message += '\nBaca selengkapnya di aplikasi *SiGuyub*!\n';
    
    final domain = AppConfig.instance.isProd 
        ? 'microfintech-prod.web.app' 
        : 'microfintech-paguyuban.web.app';

    message += '\nLink: https://$domain/broadcasts/${broadcast.id}';

    Share.share(message);
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final user = UserService.instance.currentUser;
    final canCreateBroadcast = user?.isKetua ?? false;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Informasi'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(50.h),
          child: Container(
            margin: EdgeInsets.fromLTRB(24.w, 4.h, 24.w, 12.h),
            padding: EdgeInsets.all(4.w),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(20.r),
              border: Border.all(color: Colors.white.withOpacity(0.2)),
            ),
            child: TabBar(
              controller: _tabController,
              indicator: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
              ),
              indicatorSize: TabBarIndicatorSize.tab,
              labelStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp),
              unselectedLabelStyle: TextStyle(fontWeight: FontWeight.w600, fontSize: 13.sp),
              labelColor: AppTheme.primaryColor,
              unselectedLabelColor: Colors.white,
              dividerColor: Colors.transparent,
              tabs: [
                if (canCreateBroadcast) const Tab(text: 'BUAT BARU'),
                const Tab(text: 'RIWAYAT'),
              ],
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          // 1. Base Gradient Background
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
            ),
          ),
          
          // 2. Mesh Gradient Effects (Decorative Blurs)
          Positioned(
            top: -100.h,
            left: -100.w,
            child: _buildBlurCircle(300.w, AppTheme.primaryColor.withOpacity(0.4)),
          ),
          Positioned(
            top: 50.h,
            right: -50.w,
            child: _buildBlurCircle(200.w, AppTheme.secondaryColor.withOpacity(0.3)),
          ),
          Positioned(
            top: 200.h,
            left: 50.w,
            child: _buildBlurCircle(150.w, Colors.cyan.withOpacity(0.2)),
          ),

          // 3. Wavy Header Shape
          ClipPath(
            clipper: HeaderWaveClipper(),
            child: Container(
              height: 280.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    AppTheme.primaryColor,
                    AppTheme.primaryColor.withBlue(220),
                    AppTheme.secondaryColor,
                  ],
                ),
              ),
              child: Stack(
                children: [
                  Positioned(
                    right: -20.w,
                    top: 20.h,
                    child: Icon(
                      Icons.campaign_rounded,
                      size: 180.sp,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // 4. TabBarView Content
          Padding(
            padding: EdgeInsets.only(top: 150.h),
            child: TabBarView(
              controller: _tabController,
              children: [
                if (canCreateBroadcast) _buildCreateTab(isDark),
                _buildHistoryTab(isDark),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCreateTab(bool isDark) {
    return SingleChildScrollView(
      physics: const BouncingScrollPhysics(),
      padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: 10.h),
            _buildFormSection(
              title: 'Informasi Utama',
              icon: Icons.info_outline_rounded,
              isDark: isDark,
              child: Column(
                children: [
                  TextFormField(
                    controller: _titleController,
                    decoration: InputDecoration(
                      labelText: 'Judul Informasi',
                      hintText: 'Contoh: Kerja Bakti Rutin',
                      prefixIcon: const Icon(Icons.title_rounded, color: AppTheme.primaryColor),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                  ),
                  SizedBox(height: 16.h),
                  TextFormField(
                    controller: _bodyController,
                    maxLines: 5,
                    decoration: InputDecoration(
                      labelText: 'Isi Pesan',
                      hintText: 'Tuliskan detail informasi di sini...',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        borderSide: BorderSide.none,
                      ),
                      filled: true,
                      fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                      alignLabelWithHint: true,
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                  ),
                ],
              ),
            ),
            SizedBox(height: 20.h),

            _buildFormSection(
              title: 'Pengaturan Target',
              icon: Icons.people_alt_outlined,
              isDark: isDark,
              child: DropdownButtonFormField<String>(
                value: _targetRole,
                decoration: InputDecoration(
                  labelText: 'Target Penerima',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                  prefixIcon: const Icon(Icons.person_search_rounded, color: AppTheme.primaryColor),
                ),
                dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                items: const [
                  DropdownMenuItem(value: 'all', child: Text('Semua Anggota')),
                  DropdownMenuItem(value: 'anggota', child: Text('Hanya Anggota')),
                  DropdownMenuItem(value: 'admin', child: Text('Hanya Admin')),
                ],
                onChanged: (v) => setState(() => _targetRole = v!),
              ),
            ),
            SizedBox(height: 20.h),

            _buildFormSection(
              title: 'Lampiran (Opsional)',
              icon: Icons.attach_file_rounded,
              isDark: isDark,
              child: InkWell(
                onTap: _pickFile,
                borderRadius: BorderRadius.circular(12.r),
                child: Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: _selectedFile != null ? AppTheme.primaryColor : Colors.transparent,
                      width: 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: EdgeInsets.all(10.w),
                        decoration: BoxDecoration(
                          color: (_selectedFile == null ? Colors.grey : AppTheme.primaryColor).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          _selectedFile == null 
                              ? Icons.cloud_upload_outlined 
                              : (_selectedFile!.extension == 'pdf' ? Icons.picture_as_pdf : Icons.image),
                          color: _selectedFile == null ? Colors.grey : AppTheme.primaryColor,
                          size: 24.sp,
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedFile?.name ?? 'Pilih File',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 14.sp,
                                color: isDark ? Colors.white : Colors.black87,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              _selectedFile == null 
                                  ? 'Format: JPG, PNG, PDF (Max 5MB)' 
                                  : '${(_selectedFile!.size / 1024).toStringAsFixed(1)} KB',
                              style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                            ),
                          ],
                        ),
                      ),
                      if (_selectedFile != null)
                        IconButton(
                          icon: const Icon(Icons.close, color: Colors.red),
                          onPressed: () => setState(() => _selectedFile = null),
                        )
                      else
                        const Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey),
                    ],
                  ),
                ),
              ),
            ),
            
            SizedBox(height: 32.h),

            // Submit Button
            Container(
              height: 56.h,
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
              child: ElevatedButton.icon(
                onPressed: _isUploading ? null : _sendBroadcast,
                icon: _isUploading 
                  ? SizedBox(width: 20.w, height: 20.w, child: const CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.send_rounded),
                label: Text(
                  _isUploading ? 'Sedang Mengirim...' : 'Kirim Informasi',
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuotaInfoCard(bool isDark) {
    final tenantId = TenantService.instance.currentTenantId!;
    final now = DateTime.now();
    final startOfMonth = DateTime(now.year, now.month, 1);
    final nextMonth = DateTime(now.year, now.month + 1, 1);

    return StreamBuilder<int>(
      stream: Stream.fromFuture(_firestoreService.getBroadcastCountRange(tenantId, startOfMonth, now)),
      builder: (context, snapshot) {
        final count = snapshot.data ?? 0;
        final remaining = (15 - count).clamp(0, 15);
        final percent = (count / 15).clamp(0.0, 1.0);
        
        return Container(
          padding: EdgeInsets.all(20.w),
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
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Kuota Informasi Bulan Ini',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.bold,
                          color: isDark ? Colors.white70 : Colors.grey[800],
                        ),
                      ),
                      Text(
                        'Reset pada ${DateFormat('d MMMM yyyy', 'id_ID').format(nextMonth)}',
                        style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                      ),
                    ],
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: AppTheme.primaryColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(
                      'Free Plan',
                      style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              ClipRRect(
                borderRadius: BorderRadius.circular(8.r),
                child: LinearProgressIndicator(
                  value: percent,
                  minHeight: 8.h,
                  backgroundColor: isDark ? Colors.white10 : Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation(percent > 0.8 ? Colors.red : AppTheme.primaryColor),
                ),
              ),
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  RichText(
                    text: TextSpan(
                      style: TextStyle(fontSize: 13.sp, color: isDark ? Colors.white : Colors.black87),
                      children: [
                        TextSpan(text: '$count ', style: const TextStyle(fontWeight: FontWeight.bold)),
                        const TextSpan(text: 'dari '),
                        const TextSpan(text: '15 ', style: TextStyle(fontWeight: FontWeight.bold)),
                        const TextSpan(text: 'digunakan'),
                      ],
                    ),
                  ),
                  Text(
                    'Sisa: $remaining',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: percent > 0.8 ? Colors.red : Colors.green,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      }
    );
  }

  void _showQuotaExceededDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
        title: Column(
          children: [
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.red.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.block_rounded, color: Colors.red, size: 40.sp),
            ),
            SizedBox(height: 16.h),
            Text(
              'Kuota Terlampaui',
              textAlign: TextAlign.center,
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18.sp),
            ),
          ],
        ),
        content: Text(
          'Grup Anda telah mencapai batas maksimal 15 informasi bulan ini. Upgrade ke Premium PRO untuk mendapatkan kuota tidak terbatas.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
        ),
        actionsPadding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.h),
        actions: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  context.push('/tenant-settings?action=upgrade');
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryColor,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                ),
                child: const Text('Upgrade ke PROSekarang', style: TextStyle(fontWeight: FontWeight.bold)),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Tutup', style: TextStyle(color: Colors.grey)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFormSection({
    required String title,
    required IconData icon,
    required bool isDark,
    required Widget child,
  }) {
    return Container(
      padding: EdgeInsets.all(20.w),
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
          Row(
            children: [
              Icon(icon, color: AppTheme.primaryColor, size: 20.sp),
              SizedBox(width: 10.w),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: isDark ? Colors.white : Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 20.h),
          child,
        ],
      ),
    );
  }

  Widget _buildHistoryTab(bool isDark) {
    final tenantId = TenantService.instance.currentTenantId;
    if (tenantId == null) return const Center(child: Text('Tenant tidak valid'));

    return StreamBuilder<List<BroadcastModel>>(
      stream: _firestoreService.getBroadcastsStream(tenantId),
      builder: (context, snapshot) {
        if (snapshot.hasError) return Center(child: Text('Error: ${snapshot.error}'));
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
        }

        final items = snapshot.data ?? [];
        if (items.isEmpty) {
          return _buildEmptyState();
        }

        final user = UserService.instance.currentUser;
        if (user == null) return const Center(child: Text('User tidak ditemukan'));

        // Case: Ketua or Bendahara can see all
        if (user.isKetua || user.isBendahara || user.role == UserRole.superadmin) {
          return _buildHistoryList(items, isDark);
        }

        // Case: Anggota needs to fetch joining date
        return FutureBuilder<MemberModel?>(
          future: user.linkedMemberId != null
              ? _firestoreService.getMember(tenantId, user.linkedMemberId!)
              : Future.value(null),
          builder: (context, memberSnapshot) {
            if (memberSnapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator(color: AppTheme.primaryColor));
            }

            final member = memberSnapshot.data;
            if (member == null) return _buildHistoryList(items, isDark); // Fallback to all if member not found

            // Filter items: only created at or after joinedAt
            final filteredItems = items.where((broadcast) {
              return !broadcast.createdAt.isBefore(member.joinedAt);
            }).toList();

            if (filteredItems.isEmpty) return _buildEmptyState();

            return _buildHistoryList(filteredItems, isDark);
          },
        );
      },
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.campaign_outlined, size: 80.sp, color: Colors.grey[300]),
          SizedBox(height: 16.h),
          Text(
            'Belum ada informasi',
            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryList(List<BroadcastModel> items, bool isDark) {
    return ListView.builder(
      itemCount: items.length,
      padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 100.h),
      physics: const BouncingScrollPhysics(),
      itemBuilder: (context, index) {
            final item = items[index];
            final isRead = item.readBy.contains(UserService.instance.currentUser?.linkedMemberId);

            return TweenAnimationBuilder(
              duration: Duration(milliseconds: 300 + (index * 100)),
              tween: Tween<double>(begin: 0, end: 1),
              builder: (context, value, child) {
                return Opacity(
                  opacity: value,
                  child: Transform.translate(
                    offset: Offset(0, 30 * (1 - value)),
                    child: child,
                  ),
                );
              },
              child: Container(
                margin: EdgeInsets.only(bottom: 16.h),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(isDark ? 0.3 : 0.05),
                      blurRadius: 15,
                      offset: const Offset(0, 8),
                    ),
                  ],
                  border: Border.all(
                    color: !isRead 
                        ? AppTheme.primaryColor.withOpacity(0.2) 
                        : (isDark ? Colors.white.withOpacity(0.05) : Colors.transparent),
                  ),
                ),
                child: InkWell(
                  onTap: () => context.push('/broadcasts/${item.id}'),
                  borderRadius: BorderRadius.circular(20.r),
                  child: Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: EdgeInsets.all(10.w),
                              decoration: BoxDecoration(
                                color: (isRead ? Colors.grey : AppTheme.primaryColor).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.campaign_rounded, 
                                color: isRead ? Colors.grey : AppTheme.primaryColor,
                                size: 24.sp,
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    item.title,
                                    style: TextStyle(
                                      fontWeight: isRead ? FontWeight.normal : FontWeight.bold,
                                      fontSize: 16.sp,
                                      color: isDark ? Colors.white : Colors.black87,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  Text(
                                    '${DateFormat('dd MMM, HH:mm').format(item.createdAt)} • ${item.senderName}',
                                    style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                                  ),
                                ],
                              ),
                            ),
                            if (!isRead)
                              Container(
                                width: 10.w,
                                height: 10.w,
                                decoration: const BoxDecoration(
                                  color: Colors.red,
                                  shape: BoxShape.circle,
                                ),
                              ),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        Text(
                          item.body,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isDark ? Colors.white70 : Colors.grey.shade800,
                            fontSize: 14.sp,
                            height: 1.4,
                          ),
                        ),
                        SizedBox(height: 16.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            if (item.attachmentUrl != null)
                              Padding(
                                padding: EdgeInsets.only(right: 8.w),
                                child: Icon(Icons.attach_file_rounded, size: 16.sp, color: Colors.grey),
                              ),
                            TextButton.icon(
                              onPressed: () => _shareBroadcast(item),
                              icon: Icon(Icons.share_rounded, size: 14.sp),
                              label: Text('Bagikan', style: TextStyle(fontSize: 12.sp)),
                              style: TextButton.styleFrom(
                                foregroundColor: Colors.grey,
                                padding: EdgeInsets.symmetric(horizontal: 8.w),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                            SizedBox(width: 4.w),
                            Container(
                              decoration: BoxDecoration(
                                gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              child: ElevatedButton(
                                onPressed: () => context.push('/broadcasts/${item.id}'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.transparent,
                                  foregroundColor: Colors.white,
                                  elevation: 0,
                                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10.r)),
                                  minimumSize: Size.zero,
                                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                                ),
                                child: Text('Baca Selengkapnya', style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold)),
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
          },
        );
      }


  Widget _buildBlurCircle(double size, Color color) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: color,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(size / 2),
        child: BackdropFilter(
          filter: image_filter.ImageFilter.blur(sigmaX: 40, sigmaY: 40),
          child: Container(color: Colors.transparent),
        ),
      ),
    );
  }
}

class HeaderWaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    var path = Path();
    path.lineTo(0, size.height - 60);
    
    var firstControlPoint = Offset(size.width / 4, size.height);
    var firstEndPoint = Offset(size.width / 2, size.height - 30);
    path.quadraticBezierTo(firstControlPoint.dx, firstControlPoint.dy,
        firstEndPoint.dx, firstEndPoint.dy);

    var secondControlPoint = Offset(size.width * 3 / 4, size.height - 60);
    var secondEndPoint = Offset(size.width, size.height - 20);
    path.quadraticBezierTo(secondControlPoint.dx, secondControlPoint.dy,
        secondEndPoint.dx, secondEndPoint.dy);

    path.lineTo(size.width, 0);
    path.close();
    return path;
  }

  @override
  bool shouldReclip(CustomClipper<Path> oldClipper) => false;
}
