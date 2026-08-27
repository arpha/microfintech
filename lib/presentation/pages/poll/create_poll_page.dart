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

import 'package:microfintech/services/ad_service.dart';

class CreatePollPage extends StatefulWidget {
  final PollModel? poll;
  const CreatePollPage({super.key, this.poll});

  @override
  State<CreatePollPage> createState() => _CreatePollPageState();
}

class _CreatePollPageState extends State<CreatePollPage> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  late final TextEditingController _titleController;
  late final TextEditingController _descriptionController;
  late final List<TextEditingController> _optionControllers;
  
  late DateTime _deadline;
  bool _isLoading = false;

  bool get isEditing => widget.poll != null;

  String? get _tenantId => TenantService.instance.currentTenantId;
  UserModel? get _currentUser => UserService.instance.currentUser;

  @override
  void initState() {
    super.initState();
    final poll = widget.poll;
    _titleController = TextEditingController(text: poll?.title ?? '');
    _descriptionController = TextEditingController(text: poll?.description ?? '');
    _deadline = poll?.deadline ?? DateTime.now().add(const Duration(days: 7));

    if (poll != null && poll.options.isNotEmpty) {
      _optionControllers = poll.options.map((opt) => TextEditingController(text: opt)).toList();
    } else {
      _optionControllers = [
        TextEditingController(),
        TextEditingController(),
      ];
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    for (var c in _optionControllers) {
      c.dispose();
    }
    super.dispose();
  }

  void _addOption() {
    setState(() {
      _optionControllers.add(TextEditingController());
    });
  }

  void _removeOption(int index) {
    if (_optionControllers.length > 2) {
      setState(() {
        _optionControllers[index].dispose();
        _optionControllers.removeAt(index);
      });
    }
  }

  Future<void> _selectDeadline() async {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final primaryColor = AppTheme.primaryColor;

    Widget themeBuilder(BuildContext context, Widget? child) {
      return Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.fromSeed(
            seedColor: primaryColor,
            brightness: isDark ? Brightness.dark : Brightness.light,
            primary: primaryColor,
            onPrimary: Colors.white,
            surface: isDark ? const Color(0xFF1E293B) : Colors.white,
            onSurface: isDark ? Colors.white : Colors.black87,
          ),
          datePickerTheme: DatePickerThemeData(
            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            headerBackgroundColor: primaryColor,
            headerForegroundColor: Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
          ),
          timePickerTheme: TimePickerThemeData(
            backgroundColor: isDark ? const Color(0xFF1E293B) : Colors.white,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24.r)),
            dayPeriodBorderSide: BorderSide(color: isDark ? Colors.white24 : Colors.grey.shade300),
          ),
          textButtonTheme: TextButtonThemeData(
            style: TextButton.styleFrom(
              foregroundColor: primaryColor,
              textStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 14.sp),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            ),
          ),
        ),
        child: Transform.scale(
          scale: 1.5,
          child: child!,
        ),
      );
    }

    final date = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: themeBuilder,
    );

    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_deadline),
        builder: themeBuilder,
      );
      
      if (time != null && mounted) {
        setState(() {
          _deadline = DateTime(date.year, date.month, date.day, time.hour, time.minute);
        });
      }
    }
  }

  Future<void> _createOrUpdatePoll() async {
    if (!_formKey.currentState!.validate()) return;
    if (_tenantId == null || _currentUser == null) return;

    final options = _optionControllers
        .map((c) => c.text.trim())
        .where((t) => t.isNotEmpty)
        .toList();

    if (options.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal 2 opsi pilihan')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      if (isEditing) {
        final updatedPoll = PollModel(
          id: widget.poll!.id,
          tenantId: _tenantId!,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          options: options,
          createdBy: widget.poll!.createdBy,
          creatorName: widget.poll!.creatorName,
          createdAt: widget.poll!.createdAt,
          deadline: _deadline,
          isActive: _deadline.isAfter(DateTime.now()),
        );

        await _firestoreService.updatePoll(_tenantId!, updatedPoll);

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Polling berhasil diperbarui'),
              backgroundColor: Colors.green,
            ),
          );
          context.pop();
        }
      } else {
        final poll = PollModel(
          id: '',
          tenantId: _tenantId!,
          title: _titleController.text.trim(),
          description: _descriptionController.text.trim().isEmpty
              ? null
              : _descriptionController.text.trim(),
          options: options,
          createdBy: _currentUser!.id,
          creatorName: _currentUser!.name,
          createdAt: DateTime.now(),
          deadline: _deadline,
          isActive: true,
        );

        await _firestoreService.createPoll(_tenantId!, poll);

        // Show Interstitial Ad (Monetization)
        await AdService.instance.showInterstitialAd();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Polling berhasil dibuat'),
              backgroundColor: Colors.green,
            ),
          );
          context.pop();
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal menyimpan polling: $e')),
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
    final primaryColor = AppTheme.primaryColor;
    final topPadding = MediaQuery.of(context).padding.top + kToolbarHeight + 20.h;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Polling' : 'Buat Polling Baru'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        centerTitle: true,
        scrolledUnderElevation: 0, // Ensures no color change on scroll
      ),
      body: Stack(
        children: [
          // Premium Header Background (Fixed)
          Container(
            height: 250.h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  primaryColor,
                  primaryColor.withOpacity(0.8),
                  AppTheme.secondaryColor.withOpacity(0.6),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(32.r),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -60.h,
                  left: -40.w,
                  child: Container(
                    width: 180.w,
                    height: 180.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.1),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 20.h,
                  right: -20.w,
                  child: Container(
                    width: 140.w,
                    height: 140.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          // Scrollable Content
          SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(20.w, topPadding, 20.w, 20.h),
            physics: const BouncingScrollPhysics(),
            child: Column(
              children: [
                // Main Form Card
                Container(
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.white,
                    borderRadius: BorderRadius.circular(24.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(isDark ? 0.3 : 0.08),
                        blurRadius: 24,
                        offset: const Offset(0, 12),
                      ),
                    ],
                  ),
                  padding: EdgeInsets.all(24.w),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _buildSectionTitle('Informasi Utama', isDark),
                        SizedBox(height: 16.h),
                        
                        // Title Input
                        TextFormField(
                          controller: _titleController,
                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16.sp),
                          decoration: _buildInputDecoration(
                            label: 'Judul Polling',
                            hint: 'Misal: Agenda Gathering',
                            icon: Icons.poll_rounded,
                            isDark: isDark,
                          ),
                          validator: (v) => v?.trim().isEmpty ?? true ? 'Judul wajib diisi' : null,
                        ),
                        SizedBox(height: 20.h),
                        
                        // Description Input
                        TextFormField(
                          controller: _descriptionController,
                          style: TextStyle(fontSize: 14.sp),
                          maxLines: 3,
                          decoration: _buildInputDecoration(
                            label: 'Deskripsi (Opsional)',
                            hint: 'Tambahkan detail atau konteks...',
                            icon: Icons.description_rounded,
                            isDark: isDark,
                          ),
                        ),
                        SizedBox(height: 28.h),
                        
                        Divider(color: isDark ? Colors.white10 : Colors.grey[100], height: 1),
                        SizedBox(height: 28.h),

                        // Deadline Section
                        _buildSectionTitle('Batas Waktu', isDark),
                        SizedBox(height: 16.h),
                        InkWell(
                          onTap: _selectDeadline,
                          borderRadius: BorderRadius.circular(16.r),
                          child: Container(
                            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.black.withOpacity(0.2) : Colors.grey[50],
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(
                                color: isDark ? Colors.white10 : Colors.grey[200]!,
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(10.w),
                                  decoration: BoxDecoration(
                                    color: primaryColor.withOpacity(0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Icon(Icons.calendar_month_rounded, color: primaryColor, size: 20.sp),
                                ),
                                SizedBox(width: 16.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Voting Berakhir Pada',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: isDark ? Colors.white60 : Colors.grey[600],
                                        ),
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        dateFormat.format(_deadline),
                                        style: TextStyle(
                                          fontSize: 15.sp, 
                                          fontWeight: FontWeight.bold,
                                          color: isDark ? Colors.white : Colors.grey[800],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Icon(Icons.edit_rounded, color: Colors.grey[400], size: 18.sp),
                              ],
                            ),
                          ),
                        ),
                        SizedBox(height: 28.h),
                        
                        Divider(color: isDark ? Colors.white10 : Colors.grey[100], height: 1),
                        SizedBox(height: 28.h),

                        // Options Section
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            _buildSectionTitle('Opsi Pilihan', isDark),
                            TextButton.icon(
                              onPressed: _addOption,
                              icon: Icon(Icons.add_circle_rounded, size: 18.sp),
                              label: const Text('Tambah Opsi'),
                              style: TextButton.styleFrom(
                                foregroundColor: primaryColor,
                                textStyle: TextStyle(fontWeight: FontWeight.bold, fontSize: 13.sp),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        
                        ListView.separated(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: _optionControllers.length,
                          separatorBuilder: (c, i) => SizedBox(height: 12.h),
                          itemBuilder: (context, index) {
                            return Row(
                              children: [
                                Expanded(
                                  child: TextFormField(
                                    controller: _optionControllers[index],
                                    style: TextStyle(fontSize: 14.sp),
                                    decoration: _buildInputDecoration(
                                      label: 'Opsi ${index + 1}',
                                      hint: 'Masukkan pilihan...',
                                      icon: Icons.check_circle_outline_rounded,
                                      isDark: isDark,
                                    ),
                                    validator: (v) => v?.trim().isEmpty ?? true ? 'Opsi wajib diisi' : null,
                                  ),
                                ),
                                if (_optionControllers.length > 2) ...[
                                  SizedBox(width: 12.w),
                                  Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      onTap: () => _removeOption(index),
                                      borderRadius: BorderRadius.circular(12.r),
                                      child: Container(
                                        padding: EdgeInsets.all(12.w),
                                        decoration: BoxDecoration(
                                          color: Colors.red.withOpacity(0.1),
                                          borderRadius: BorderRadius.circular(12.r),
                                        ),
                                        child: Icon(Icons.delete_outline_rounded, color: Colors.red, size: 20.sp),
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            );
                          },
                        ),
                        
                        SizedBox(height: 40.h),

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: _isLoading ? null : _createOrUpdatePoll,
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              backgroundColor: primaryColor,
                              foregroundColor: Colors.white,
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                              elevation: 8,
                              shadowColor: primaryColor.withOpacity(0.4),
                            ),
                            child: _isLoading
                                ? SizedBox(
                                    width: 24.w,
                                    height: 24.w,
                                    child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(isEditing ? Icons.save_rounded : Icons.rocket_launch_rounded),
                                      SizedBox(width: 12.w),
                                      Text(
                                        isEditing ? 'Simpan Perubahan' : 'Terbitkan Polling',
                                        style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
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
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 16.sp,
        fontWeight: FontWeight.bold,
        color: isDark ? Colors.white : const Color(0xFF1E293B),
        letterSpacing: 0.5,
      ),
    );
  }

  InputDecoration _buildInputDecoration({
    required String label,
    required String hint,
    required IconData icon,
    required bool isDark,
  }) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: Icon(icon, size: 20.sp, color: isDark ? Colors.white54 : Colors.grey[400]),
      filled: true,
      fillColor: isDark ? Colors.black.withOpacity(0.2) : Colors.grey[50],
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(color: isDark ? Colors.white10 : Colors.grey[200]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16.r),
        borderSide: BorderSide(color: AppTheme.primaryColor),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      labelStyle: TextStyle(color: isDark ? Colors.white54 : Colors.grey[600]),
      hintStyle: TextStyle(color: isDark ? Colors.white24 : Colors.grey[400]),
    );
  }
}
