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

class CreatePollDialog extends StatefulWidget {
  final PollModel? poll;
  const CreatePollDialog({super.key, this.poll});

  static Future<void> show(BuildContext context, {PollModel? poll}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: CreatePollDialog(poll: poll),
      ),
    );
  }

  @override
  State<CreatePollDialog> createState() => _CreatePollDialogState();
}

class _CreatePollDialogState extends State<CreatePollDialog> {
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

    final date = await showDatePicker(
      context: context,
      initialDate: _deadline,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      builder: (context, child) {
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
          ),
          child: child!,
        );
      },
    );

    if (date != null && mounted) {
      final time = await showTimePicker(
        context: context,
        initialTime: TimeOfDay.fromDateTime(_deadline),
        builder: (context, child) {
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
            ),
            child: child!,
          );
        },
      );

      if (time != null && mounted) {
        setState(() {
          _deadline = DateTime(
            date.year,
            date.month,
            date.day,
            time.hour,
            time.minute,
          );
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
          Navigator.pop(context);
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

        // Notify all members via topic
        try {
          await _firestoreService.sendTopicNotification(
            tenantId: _tenantId!,
            title: '🗳️ Polling Baru: ${poll.title}',
            body: '${_currentUser!.name} membuat polling baru. Berikan suaramu sekarang!',
            type: 'poll',
            extraData: {'pollId': poll.id},
          );
        } catch (e) {
          debugPrint('Failed to send poll notification: $e');
        }

        await AdService.instance.showInterstitialAd();

        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Polling berhasil dibuat'),
              backgroundColor: Colors.green,
            ),
          );
          Navigator.pop(context);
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
    final secondaryColor = AppTheme.secondaryColor;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.25),
            blurRadius: 24,
            offset: const Offset(0, -8),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle pill
          SizedBox(height: 12.h),
          Container(
            width: 44.w,
            height: 4.5.h,
            decoration: BoxDecoration(
              color: isDark ? Colors.grey[700] : Colors.grey[300],
              borderRadius: BorderRadius.circular(10.r),
            ),
          ),
          SizedBox(height: 12.h),

          // Header with gradient icon & title
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 20.w),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [primaryColor, secondaryColor],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: primaryColor.withOpacity(0.3),
                        blurRadius: 10,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isEditing ? Icons.edit_note_rounded : Icons.how_to_vote_rounded,
                    color: Colors.white,
                    size: 22.sp,
                  ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Text(
                    isEditing ? 'Edit Polling' : 'Buat Polling Baru',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      letterSpacing: -0.4,
                      color: isDark ? Colors.white : const Color(0xFF0F172A),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    borderRadius: BorderRadius.circular(20.r),
                    child: Container(
                      padding: EdgeInsets.all(6.w),
                      decoration: BoxDecoration(
                        color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade200,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.close_rounded,
                        size: 20.sp,
                        color: isDark ? Colors.white70 : Colors.grey[700],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          Divider(height: 1, thickness: 1, color: isDark ? Colors.white10 : Colors.grey.shade200),

          // Form Body
          Flexible(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title Field Card
                    _buildSectionLabel('Pertanyaan / Judul Polling', isRequired: true, icon: Icons.help_outline_rounded),
                    SizedBox(height: 8.h),
                    TextFormField(
                      controller: _titleController,
                      validator: (val) => val == null || val.trim().isEmpty ? 'Judul polling tidak boleh kosong' : null,
                      style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w600),
                      decoration: InputDecoration(
                        hintText: 'Contoh: Pilih lokasi acara silaturahmi?',
                        hintStyle: TextStyle(fontSize: 13.5.sp, color: Colors.grey, fontWeight: FontWeight.normal),
                        prefixIcon: Icon(Icons.title_rounded, color: primaryColor, size: 20.sp),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16.r),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                      ),
                    ),
                    SizedBox(height: 18.h),

                    // Description Field
                    _buildSectionLabel('Deskripsi / Catatan Tambahan', isRequired: false, icon: Icons.notes_rounded),
                    SizedBox(height: 8.h),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 2,
                      style: TextStyle(fontSize: 14.sp),
                      decoration: InputDecoration(
                        hintText: 'Berikan rincian singkat jika diperlukan...',
                        hintStyle: TextStyle(fontSize: 13.5.sp, color: Colors.grey),
                        prefixIcon: Icon(Icons.description_outlined, color: primaryColor, size: 20.sp),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(16.r),
                          borderSide: BorderSide.none,
                        ),
                        filled: true,
                        fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // Options Section
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildSectionLabel('Opsi Pilihan', isRequired: true, icon: Icons.list_alt_rounded),
                        Material(
                          color: Colors.transparent,
                          child: InkWell(
                            onTap: _addOption,
                            borderRadius: BorderRadius.circular(12.r),
                            child: Container(
                              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(Icons.add_circle_outline_rounded, size: 16.sp, color: primaryColor),
                                  SizedBox(width: 6.w),
                                  Text(
                                    'Tambah Opsi',
                                    style: TextStyle(
                                      fontSize: 12.5.sp,
                                      fontWeight: FontWeight.bold,
                                      color: primaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),

                    ...List.generate(_optionControllers.length, (index) {
                      return Padding(
                        padding: EdgeInsets.only(bottom: 10.h),
                        child: Row(
                          children: [
                            Container(
                              width: 32.w,
                              height: 32.w,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: primaryColor.withOpacity(0.15),
                                shape: BoxShape.circle,
                              ),
                              child: Text(
                                '${index + 1}',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  color: primaryColor,
                                ),
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: TextFormField(
                                controller: _optionControllers[index],
                                validator: (val) {
                                  if (index < 2 && (val == null || val.trim().isEmpty)) {
                                    return 'Opsi ${index + 1} wajib diisi';
                                  }
                                  return null;
                                },
                                style: TextStyle(fontSize: 14.sp),
                                decoration: InputDecoration(
                                  hintText: 'Masukkan pilihan ${index + 1}',
                                  hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(16.r),
                                    borderSide: BorderSide.none,
                                  ),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                                ),
                              ),
                            ),
                            if (_optionControllers.length > 2) ...[
                              SizedBox(width: 6.w),
                              IconButton(
                                icon: Icon(Icons.remove_circle_outline_rounded, color: Colors.red.shade400, size: 22.sp),
                                onPressed: () => _removeOption(index),
                                tooltip: 'Hapus opsi',
                              ),
                            ],
                          ],
                        ),
                      );
                    }),
                    SizedBox(height: 20.h),

                    // Deadline Picker Card
                    _buildSectionLabel('Batas Waktu Polling', isRequired: true, icon: Icons.timer_outlined),
                    SizedBox(height: 8.h),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _selectDeadline,
                        borderRadius: BorderRadius.circular(16.r),
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            color: isDark ? const Color(0xFF1E293B) : Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: primaryColor.withOpacity(0.25),
                            ),
                          ),
                          child: Row(
                            children: [
                              Container(
                                padding: EdgeInsets.all(8.w),
                                decoration: BoxDecoration(
                                  color: primaryColor.withOpacity(0.12),
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                child: Icon(Icons.event_available_rounded, color: primaryColor, size: 20.sp),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Tutup Pada:',
                                      style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      dateFormat.format(_deadline),
                                      style: TextStyle(
                                        fontSize: 13.5.sp,
                                        fontWeight: FontWeight.bold,
                                        color: isDark ? Colors.white : const Color(0xFF0F172A),
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              SizedBox(width: 8.w),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.white.withOpacity(0.08) : Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(10.r),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      'Ubah',
                                      style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600, color: primaryColor),
                                    ),
                                    SizedBox(width: 4.w),
                                    Icon(Icons.edit_calendar_rounded, size: 14.sp, color: primaryColor),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(height: 28.h),

                    // Submit Button with Gradient
                    Container(
                      width: double.infinity,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [primaryColor, secondaryColor],
                          begin: Alignment.centerLeft,
                          end: Alignment.centerRight,
                        ),
                        borderRadius: BorderRadius.circular(18.r),
                        boxShadow: [
                          BoxShadow(
                            color: primaryColor.withOpacity(0.35),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: _isLoading ? null : _createOrUpdatePoll,
                        style: ElevatedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18.r)),
                        ),
                        child: _isLoading
                            ? SizedBox(
                                width: 22.w,
                                height: 22.w,
                                child: const CircularProgressIndicator(color: Colors.white, strokeWidth: 2.5),
                              )
                            : Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    isEditing ? Icons.check_circle_rounded : Icons.send_rounded,
                                    color: Colors.white,
                                    size: 20.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Text(
                                    isEditing ? 'Simpan Perubahan' : 'Terbitkan Polling',
                                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold, color: Colors.white),
                                  ),
                                ],
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionLabel(String title, {required bool isRequired, required IconData icon}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Row(
      children: [
        Icon(icon, size: 16.sp, color: AppTheme.primaryColor),
        SizedBox(width: 6.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 13.5.sp,
            fontWeight: FontWeight.bold,
            color: isDark ? Colors.white70 : const Color(0xFF334155),
          ),
        ),
        if (isRequired)
          Text(
            ' *',
            style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold, fontSize: 14.sp),
          ),
      ],
    );
  }
}
