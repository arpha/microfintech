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

import 'package:microfintech/services/ad_service.dart';

class CreateEventPage extends StatefulWidget {
  const CreateEventPage({super.key});

  @override
  State<CreateEventPage> createState() => _CreateEventPageState();
}

class _CreateEventPageState extends State<CreateEventPage> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _locationController = TextEditingController();
  final _onlineLinkController = TextEditingController();
  
  EventType _eventType = EventType.kumpul;
  AttendanceMode _attendanceMode = AttendanceMode.offline;
  DateTime _eventDate = DateTime.now().add(const Duration(days: 1));
  bool _isPublic = true;
  List<String> _invitedMemberIds = [];
  bool _isLoading = false;

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    _locationController.dispose();
    _onlineLinkController.dispose();
    super.dispose();
  }

  Future<void> _selectDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _eventDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: ColorScheme.fromSeed(
              seedColor: AppTheme.primaryColor,
              brightness: isDark ? Brightness.dark : Brightness.light,
            ).copyWith(
              primary: AppTheme.primaryColor,
              onPrimary: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_eventDate),
        builder: (context, child) {
          final isDark = Theme.of(context).brightness == Brightness.dark;
          return Theme(
            data: Theme.of(context).copyWith(
              colorScheme: ColorScheme.fromSeed(
                seedColor: AppTheme.primaryColor,
                brightness: isDark ? Brightness.dark : Brightness.light,
              ).copyWith(
                primary: AppTheme.primaryColor,
                onPrimary: Colors.white,
              ),
            ),
            child: child!,
          );
        },
      );
      if (time != null && mounted) {
        setState(() {
          _eventDate = DateTime(date.year, date.month, date.day, time.hour, time.minute);
        });
      }
    }
  }

  Future<void> _createEvent() async {
    if (!_formKey.currentState!.validate()) return;
    if (_tenantId == null || _currentUser == null) return;

    // Validate based on attendance mode
    if (_attendanceMode == AttendanceMode.offline || _attendanceMode == AttendanceMode.hybrid) {
      if (_locationController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Lokasi wajib diisi untuk mode offline/hybrid')),
        );
        return;
      }
    }
    if (_attendanceMode == AttendanceMode.online || _attendanceMode == AttendanceMode.hybrid) {
      if (_onlineLinkController.text.trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Link online wajib diisi untuk mode online/hybrid')),
        );
        return;
      }
    }

    setState(() => _isLoading = true);

    try {
      final event = EventModel(
        id: '',
        tenantId: _tenantId!,
        title: _titleController.text.trim(),
        description: _descriptionController.text.trim().isEmpty
            ? null
            : _descriptionController.text.trim(),
        eventType: _eventType,
        attendanceMode: _attendanceMode,
        location: _locationController.text.trim().isEmpty ? null : _locationController.text.trim(),
        onlineLink: _onlineLinkController.text.trim().isEmpty ? null : _onlineLinkController.text.trim(),
        eventDate: _eventDate,
        createdBy: _currentUser!.id,
        creatorName: _currentUser!.name,
        createdAt: DateTime.now(),
        isActive: true,
        invitedMemberIds: _isPublic ? null : _invitedMemberIds,
      );

      await _firestoreService.createEvent(_tenantId!, event);

      // Show Interstitial Ad (Monetization)
      await AdService.instance.showInterstitialAd();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Undangan berhasil dibuat'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat undangan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }


  @override
  Widget build(BuildContext context) {
    final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Buat Undangan'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        centerTitle: true,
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

            // Form Content
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 100.h, 16.w, 0),
              child: Form(
                key: _formKey,
                child: SingleChildScrollView(
                  physics: const BouncingScrollPhysics(),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Event Name Card
                      _buildFormSection(
                        title: 'Nama Acara',
                        icon: Icons.edit_note_rounded,
                        isDark: isDark,
                        child: TextFormField(
                          controller: _titleController,
                          decoration: InputDecoration(
                            hintText: 'Contoh: Rapat Bulanan Januari',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                          ),
                          validator: (v) => v?.trim().isEmpty ?? true ? 'Nama acara wajib diisi' : null,
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Event Type Card
                      _buildFormSection(
                        title: 'Tipe Acara',
                        icon: Icons.category_rounded,
                        isDark: isDark,
                        child: _buildEventTypeSelector(isDark),
                      ),
                      SizedBox(height: 16.h),

                      // Attendance Mode Card
                      _buildFormSection(
                        title: 'Mode Kehadiran',
                        icon: Icons.how_to_reg_rounded,
                        isDark: isDark,
                        child: _buildAttendanceModeSelector(isDark),
                      ),
                      SizedBox(height: 16.h),

                      // Date & Time Card
                      _buildFormSection(
                        title: 'Waktu Pelaksanaan',
                        icon: Icons.calendar_today_rounded,
                        isDark: isDark,
                        child: InkWell(
                          onTap: _selectDateTime,
                          borderRadius: BorderRadius.circular(12.r),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(8.w),
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryColor.withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(10.r),
                                  ),
                                  child: Icon(Icons.calendar_today_rounded, color: AppTheme.primaryColor, size: 18.sp),
                                ),
                                SizedBox(width: 12.w),
                                Text(
                                  dateFormat.format(_eventDate),
                                  style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.w500,
                                    color: isDark ? Colors.white : Colors.grey.shade800,
                                  ),
                                ),
                                const Spacer(),
                                Icon(Icons.arrow_forward_ios_rounded, size: 14.sp, color: Colors.grey),
                              ],
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Location Card (Conditional)
                      if (_attendanceMode != AttendanceMode.online) ...[
                        _buildFormSection(
                          title: 'Lokasi',
                          icon: Icons.location_on_rounded,
                          isDark: isDark,
                          child: TextFormField(
                            controller: _locationController,
                            decoration: InputDecoration(
                              hintText: 'Contoh: Balai Warga RT 01',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12.r),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                            ),
                          ),
                        ),
                        SizedBox(height: 16.h),
                      ],

                      // Link Card (Conditional)
                      if (_attendanceMode != AttendanceMode.offline) ...[
                        _buildFormSection(
                          title: 'Link Meeting',
                          icon: Icons.link_rounded,
                          isDark: isDark,
                          child: TextFormField(
                            controller: _onlineLinkController,
                            decoration: InputDecoration(
                              hintText: 'Contoh: meet.google.com/xxx-xxxx-xxx',
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12.r),
                                borderSide: BorderSide.none,
                              ),
                              filled: true,
                              fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                              prefixIcon: const Icon(Icons.link_rounded, color: Colors.grey),
                            ),
                          ),
                        ),
                        SizedBox(height: 16.h),
                      ],

                      // Description Card
                      _buildFormSection(
                        title: 'Keterangan (Opsional)',
                        icon: Icons.description_rounded,
                        isDark: isDark,
                        child: TextFormField(
                          controller: _descriptionController,
                          decoration: InputDecoration(
                            hintText: 'Keterangan tambahan tentang acara...',
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide.none,
                            ),
                            filled: true,
                            fillColor: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                          ),
                          maxLines: 3,
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Target Audience
                      _buildFormSection(
                        title: 'Target Peserta',
                        icon: Icons.people_rounded,
                        isDark: isDark,
                        child: _buildTargetAudienceSelector(isDark),
                      ),
                      SizedBox(height: 32.h),

                      // Premium Submit Button
                      _buildPremiumSubmitButton(),
                      SizedBox(height: 24.h),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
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
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF252539) : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.2 : 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(icon, color: Colors.white, size: 16.sp),
                ),
                SizedBox(width: 12.w),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: isDark ? Colors.white : Colors.grey.shade800,
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            child,
          ],
        ),
      ),
    );
  }

  Widget _buildEventTypeSelector(bool isDark) {
    return Wrap(
      spacing: 10.w,
      runSpacing: 10.h,
      children: EventType.values.map((type) {
        final isSelected = _eventType == type;
        String label;
        IconData icon;
        List<Color> gradient;
        switch (type) {
          case EventType.kumpul:
            label = 'Kumpul';
            icon = Icons.celebration_rounded;
            gradient = [const Color(0xFF8B5CF6), const Color(0xFF7C3AED)];
            break;
          case EventType.rapat:
            label = 'Rapat';
            icon = Icons.groups_rounded;
            gradient = [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)];
            break;
          case EventType.kerjaBakti:
            label = 'Kerja Bakti';
            icon = Icons.construction_rounded;
            gradient = [const Color(0xFFF59E0B), const Color(0xFFD97706)];
            break;
          case EventType.lainnya:
            label = 'Lainnya';
            icon = Icons.event_rounded;
            gradient = [Colors.grey.shade500, Colors.grey.shade600];
            break;
        }
        return GestureDetector(
          onTap: () => setState(() => _eventType = type),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            decoration: BoxDecoration(
              gradient: isSelected ? LinearGradient(colors: gradient) : null,
              color: isSelected ? null : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: isSelected ? gradient[0] : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300),
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: gradient[0].withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18.sp,
                  color: isSelected ? Colors.white : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                ),
                SizedBox(width: 8.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.grey.shade700),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildAttendanceModeSelector(bool isDark) {
    return Wrap(
      spacing: 10.w,
      runSpacing: 10.h,
      children: AttendanceMode.values.map((mode) {
        final isSelected = _attendanceMode == mode;
        String label;
        IconData icon;
        List<Color> gradient;
        switch (mode) {
          case AttendanceMode.offline:
            label = 'Langsung';
            icon = Icons.location_on_rounded;
            gradient = [const Color(0xFF10B981), const Color(0xFF059669)];
            break;
          case AttendanceMode.online:
            label = 'Online';
            icon = Icons.videocam_rounded;
            gradient = [const Color(0xFF8B5CF6), const Color(0xFF7C3AED)];
            break;
          case AttendanceMode.hybrid:
            label = 'Hybrid';
            icon = Icons.language_rounded;
            gradient = [const Color(0xFF3B82F6), const Color(0xFF1D4ED8)];
            break;
        }
        return GestureDetector(
          onTap: () => setState(() => _attendanceMode = mode),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            decoration: BoxDecoration(
              gradient: isSelected ? LinearGradient(colors: gradient) : null,
              color: isSelected ? null : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: isSelected ? gradient[0] : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300),
              ),
              boxShadow: isSelected
                  ? [
                      BoxShadow(
                        color: gradient[0].withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ]
                  : null,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  icon,
                  size: 18.sp,
                  color: isSelected ? Colors.white : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                ),
                SizedBox(width: 8.w),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                    color: isSelected ? Colors.white : (isDark ? Colors.white70 : Colors.grey.shade700),
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildTargetAudienceSelector(bool isDark) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _isPublic = true),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  decoration: BoxDecoration(
                    gradient: _isPublic ? LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]) : null,
                    color: _isPublic ? null : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: _isPublic ? AppTheme.primaryColor : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.public_rounded,
                        size: 18.sp,
                        color: _isPublic ? Colors.white : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        'Semua',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: _isPublic ? FontWeight.w600 : FontWeight.normal,
                          color: _isPublic ? Colors.white : (isDark ? Colors.white70 : Colors.grey.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: GestureDetector(
                onTap: () {
                  setState(() => _isPublic = false);
                  _showMemberSelectionDialog();
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  decoration: BoxDecoration(
                    gradient: !_isPublic ? LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]) : null,
                    color: !_isPublic ? null : (isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: !_isPublic ? AppTheme.primaryColor : (isDark ? Colors.white.withOpacity(0.1) : Colors.grey.shade300),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.person_pin_rounded,
                        size: 18.sp,
                        color: !_isPublic ? Colors.white : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        'Pilih',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: !_isPublic ? FontWeight.w600 : FontWeight.normal,
                          color: !_isPublic ? Colors.white : (isDark ? Colors.white70 : Colors.grey.shade700),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
        if (!_isPublic) ...[
          SizedBox(height: 12.h),
          InkWell(
            onTap: _showMemberSelectionDialog,
            borderRadius: BorderRadius.circular(12.r),
            child: Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: AppTheme.primaryColor.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.people_alt_rounded, color: AppTheme.primaryColor, size: 20.sp),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      _invitedMemberIds.isEmpty
                          ? 'Tap untuk memilih anggota'
                          : '${_invitedMemberIds.length} anggota dipilih',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: AppTheme.primaryColor,
                        fontSize: 13.sp,
                      ),
                    ),
                  ),
                  Icon(Icons.edit_rounded, size: 16.sp, color: AppTheme.primaryColor),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPremiumSubmitButton() {
    return Container(
      width: double.infinity,
      height: 56.h,
      decoration: BoxDecoration(
        gradient: LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.4),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _createEvent,
          borderRadius: BorderRadius.circular(16.r),
          child: Center(
            child: _isLoading
                ? SizedBox(
                    width: 24.w,
                    height: 24.w,
                    child: const CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.send_rounded, color: Colors.white, size: 22.sp),
                      SizedBox(width: 12.w),
                      Text(
                        'Kirim Undangan',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  void _showMemberSelectionDialog() {
    showDialog(
      context: context,
      builder: (context) => _MemberSelectionModal(
        initialSelectedIds: _invitedMemberIds,
        onSelected: (ids) {
          setState(() {
            _invitedMemberIds = ids;
            if (ids.isEmpty) _isPublic = true;
          });
        },
      ),
    );
  }
}

class _MemberSelectionModal extends StatefulWidget {
  final List<String> initialSelectedIds;
  final Function(List<String>) onSelected;

  const _MemberSelectionModal({
    required this.initialSelectedIds,
    required this.onSelected,
  });

  @override
  State<_MemberSelectionModal> createState() => _MemberSelectionModalState();
}

class _MemberSelectionModalState extends State<_MemberSelectionModal> {
  late List<String> _selectedIds;
  String _searchQuery = '';
  final _firestoreService = FirestoreService();
  String? get _tenantId => TenantService.instance.currentTenantId;

  @override
  void initState() {
    super.initState();
    _selectedIds = List.from(widget.initialSelectedIds);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Pilih Anggota'),
      contentPadding: EdgeInsets.zero,
      content: Container(
        width: double.maxFinite,
        height: 500.h,
        padding: EdgeInsets.symmetric(horizontal: 16.w),
        child: Column(
          children: [
            SizedBox(height: 16.h),
            TextField(
              decoration: InputDecoration(
                hintText: 'Cari nama anggota...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12.r)),
                contentPadding: EdgeInsets.symmetric(vertical: 8.h),
              ),
              onChanged: (val) => setState(() => _searchQuery = val.toLowerCase()),
            ),
            SizedBox(height: 12.h),
            Expanded(
              child: StreamBuilder<List<MemberModel>>(
                stream: _firestoreService.getMembersStream(_tenantId!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final members = snapshot.data
                      ?.where((m) => m.name.toLowerCase().contains(_searchQuery))
                      .toList() ?? [];

                  if (members.isEmpty) {
                    return const Center(child: Text('Tidak ada anggota ditemukan'));
                  }

                  return ListView.builder(
                    itemCount: members.length,
                    itemBuilder: (context, index) {
                      final member = members[index];
                      final isSelected = _selectedIds.contains(member.id);
                      return CheckboxListTile(
                        title: Text(member.name),
                        subtitle: member.address != null ? Text(member.address!, style: TextStyle(fontSize: 11.sp)) : null,
                        value: isSelected,
                        onChanged: (val) {
                          setState(() {
                            if (val == true) {
                              _selectedIds.add(member.id);
                            } else {
                              _selectedIds.remove(member.id);
                            }
                          });
                        },
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Batal')),
        ElevatedButton(
          onPressed: () {
            widget.onSelected(_selectedIds);
            Navigator.pop(context);
          },
          child: const Text('Simpan'),
        ),
      ],
    );
  }
}
