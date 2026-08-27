import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/task_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:intl/intl.dart';

class AddEditTaskPage extends StatefulWidget {
  final TaskModel? task;
  const AddEditTaskPage({super.key, this.task});

  @override
  State<AddEditTaskPage> createState() => _AddEditTaskPageState();
}

class _AddEditTaskPageState extends State<AddEditTaskPage> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  
  late TextEditingController _titleController;
  late TextEditingController _descriptionController;
  TaskPriority _priority = TaskPriority.medium;
  DateTime? _deadline;
  
  MemberModel? _selectedAssignee;
  List<MemberModel> _members = [];
  bool _isLoadingMembers = true;
  bool _isSaving = false;

  String? get _tenantId => TenantService.instance.currentTenantId;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title);
    _descriptionController = TextEditingController(text: widget.task?.description);
    _priority = widget.task?.priority ?? TaskPriority.medium;
    _deadline = widget.task?.deadline;
    _loadMembers();
  }

  Future<void> _loadMembers() async {
    if (_tenantId == null) return;
    try {
      _firestoreService.getMembersStream(_tenantId!).first.then((members) {
        if (mounted) {
          setState(() {
            _members = members;
            _isLoadingMembers = false;
            if (widget.task != null) {
              _selectedAssignee = members.where((m) => m.id == widget.task!.assigneeId).firstOrNull;
            }
          });
        }
      });
    } catch (e) {
      if (mounted) setState(() => _isLoadingMembers = false);
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _selectDeadline() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _deadline ?? DateTime.now(),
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
    if (date != null) {
      setState(() => _deadline = date);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedAssignee == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Silakan pilih penerima tugas'), behavior: SnackBarBehavior.floating),
      );
      return;
    }

    setState(() => _isSaving = true);
    try {
      final user = UserService.instance.currentUser;
      if (widget.task == null) {
        final newTask = TaskModel(
          id: '',
          tenantId: _tenantId!,
          title: _titleController.text,
          description: _descriptionController.text,
          priority: _priority,
          creatorId: user?.id ?? '',
          creatorName: user?.name ?? 'Anonim',
          assigneeId: _selectedAssignee!.id,
          assigneeName: _selectedAssignee!.name,
          deadline: _deadline,
          createdAt: DateTime.now(),
        );
        await _firestoreService.createTask(_tenantId!, newTask);
      } else {
        final updatedTask = widget.task!.copyWith(
          title: _titleController.text,
          description: _descriptionController.text,
          priority: _priority,
          assigneeId: _selectedAssignee!.id,
          assigneeName: _selectedAssignee!.name,
          deadline: _deadline,
        );
        await _firestoreService.updateTask(_tenantId!, updatedTask);
      }
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Gagal menyimpan: $e')));
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF1F5F9),
      appBar: AppBar(
        title: Text(
          widget.task == null ? 'Buat Pengingat Baru' : 'Edit Pengingat',
          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w900, color: Colors.white),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.primaryColor,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: Stack(
        children: [
          // Background Decor
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: 100.h,
            child: Container(
              decoration: const BoxDecoration(
                color: AppTheme.primaryColor,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(40),
                  bottomRight: Radius.circular(40),
                ),
              ),
            ),
          ),
          
          _isLoadingMembers 
            ? const Center(child: CircularProgressIndicator(color: Colors.white)) 
            : SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 10.h),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                       _buildFormCard(isDark),
                       SizedBox(height: 40.h),
                       _buildSaveButton(),
                       SizedBox(height: 40.h),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _buildFormCard(bool isDark) {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(30.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(isDark ? 0.4 : 0.08),
            blurRadius: 30,
            offset: const Offset(0, 15),
          ),
        ],
        border: isDark ? Border.all(color: Colors.white.withOpacity(0.05)) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('INFORMASI TUGAS', isDark),
          SizedBox(height: 20.h),
          _buildTextField(
            controller: _titleController,
            label: 'Judul Tugas',
            hint: 'Contoh: Kerja Bakti Blok A',
            isDark: isDark,
            icon: Icons.title_rounded,
            validator: (v) => v == null || v.isEmpty ? 'Halaman ini tidak boleh kosong' : null,
          ),
          SizedBox(height: 20.h),
          _buildTextField(
            controller: _descriptionController,
            label: 'Deskripsi',
            hint: 'Jelaskan detail aktivitas...',
            isDark: isDark,
            maxLines: 4,
            icon: Icons.description_rounded,
            validator: (v) => v == null || v.isEmpty ? 'Halaman ini tidak boleh kosong' : null,
          ),
          SizedBox(height: 30.h),
          _buildSectionTitle('PENERIMA & PRIORITAS', isDark),
          SizedBox(height: 20.h),
          _buildAssigneePicker(isDark),
          SizedBox(height: 20.h),
          _buildPriorityPicker(isDark),
          SizedBox(height: 30.h),
          _buildSectionTitle('TENGGAT WAKTU (OPSIONAL)', isDark),
          SizedBox(height: 20.h),
          _buildDeadlinePicker(isDark),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title, bool isDark) {
    return Text(
      title,
      style: TextStyle(
        fontSize: 11.sp,
        fontWeight: FontWeight.w900,
        color: AppTheme.primaryColor.withOpacity(0.8),
        letterSpacing: 1.5,
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required bool isDark,
    required IconData icon,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14.sp, color: Colors.grey),
            SizedBox(width: 8.w),
            Text(label, style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: isDark ? Colors.grey[400] : Colors.grey[700])),
          ],
        ),
        SizedBox(height: 10.h),
        TextFormField(
          controller: controller,
          maxLines: maxLines,
          style: TextStyle(fontSize: 15.sp, color: isDark ? Colors.white : Colors.black87),
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(color: Colors.grey, fontSize: 14.sp),
            filled: true,
            fillColor: isDark ? const Color(0xFF0F172A) : Colors.grey[100],
            enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: const BorderSide(color: AppTheme.primaryColor, width: 2)),
            errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: const BorderSide(color: Colors.red, width: 1)),
            focusedErrorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: const BorderSide(color: Colors.red, width: 2)),
            contentPadding: EdgeInsets.all(18.w),
          ),
          validator: validator,
        ),
      ],
    );
  }

  Widget _buildAssigneePicker(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.person_add_rounded, size: 14.sp, color: Colors.grey),
            SizedBox(width: 8.w),
            Text('Siapa yang mengerjakan?', style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: isDark ? Colors.grey[400] : Colors.grey[700])),
          ],
        ),
        SizedBox(height: 10.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.grey[100],
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<MemberModel>(
              value: _selectedAssignee,
              hint: const Text('Pilih Anggota'),
              isExpanded: true,
              dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
              onChanged: (m) => setState(() => _selectedAssignee = m),
              items: _members.map((m) => DropdownMenuItem(
                value: m,
                child: Text(m.name, style: TextStyle(fontSize: 15.sp, color: isDark ? Colors.white : Colors.black87)),
              )).toList(),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriorityPicker(bool isDark) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.flag_rounded, size: 14.sp, color: Colors.grey),
            SizedBox(width: 8.w),
            Text('Tingkat Prioritas', style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w700, color: isDark ? Colors.grey[400] : Colors.grey[700])),
          ],
        ),
        SizedBox(height: 10.h),
        Row(
          children: TaskPriority.values.map((p) {
            final isSelected = _priority == p;
            Color color;
            String label;
            switch (p) {
              case TaskPriority.low: color = Colors.blue; label = 'Rendah'; break;
              case TaskPriority.medium: color = Colors.orange; label = 'Sedang'; break;
              case TaskPriority.high: color = Colors.red; label = 'Tinggi'; break;
            }
            return Expanded(
              child: GestureDetector(
                onTap: () => setState(() => _priority = p),
                child: Container(
                  margin: EdgeInsets.only(right: p != TaskPriority.high ? 8.w : 0),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  decoration: BoxDecoration(
                    color: isSelected ? color : (isDark ? const Color(0xFF0F172A) : Colors.grey[100]),
                    borderRadius: BorderRadius.circular(14.r),
                    border: isSelected ? null : Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.2)),
                  ),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: isSelected ? Colors.white : (isDark ? Colors.grey[400] : Colors.grey[700]),
                      fontWeight: FontWeight.w900,
                      fontSize: 12.sp,
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildDeadlinePicker(bool isDark) {
    return InkWell(
      onTap: _selectDeadline,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.all(18.w),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF0F172A) : Colors.grey[100],
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(color: AppTheme.primaryColor.withOpacity(0.15), borderRadius: BorderRadius.circular(10.r)),
              child: Icon(Icons.calendar_today_rounded, size: 20.sp, color: AppTheme.primaryColor),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Text(
                _deadline == null ? 'Pilih Tanggal' : DateFormat('EEEE, dd MMMM yyyy').format(_deadline!),
                style: TextStyle(
                  fontSize: 15.sp, 
                  fontWeight: FontWeight.w700,
                  color: _deadline == null ? Colors.grey : (isDark ? Colors.white : Colors.black87),
                ),
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Colors.grey),
          ],
        ),
      ),
    );
  }

  Widget _buildSaveButton() {
    return Container(
      width: double.infinity,
      height: 60.h,
      decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [AppTheme.primaryColor, AppTheme.secondaryColor]),
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: AppTheme.primaryColor.withOpacity(0.4),
            blurRadius: 15,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ElevatedButton(
        onPressed: _isSaving ? null : _save,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.transparent,
          foregroundColor: Colors.white,
          shadowColor: Colors.transparent,
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        ),
        child: _isSaving 
          ? const CircularProgressIndicator(color: Colors.white)
          : Text('SIMPAN PENGINGAT', style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w900, letterSpacing: 1)),
      ),
    );
  }
}
