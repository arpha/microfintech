import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/ad_service.dart';

class CreateArisanDialog extends StatefulWidget {
  final String tenantId;
  const CreateArisanDialog({super.key, required this.tenantId});

  static Future<void> show(BuildContext context, {required String tenantId}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: CreateArisanDialog(tenantId: tenantId),
      ),
    );
  }

  @override
  State<CreateArisanDialog> createState() => _CreateArisanDialogState();
}

class _CreateArisanDialogState extends State<CreateArisanDialog> {
  final _formKey = GlobalKey<FormState>();
  final _firestoreService = FirestoreService();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _searchController = TextEditingController();

  bool _isLoading = false;
  bool _isLoadingMembers = true;
  String _frequency = 'monthly';
  List<MemberModel> _activeMembers = [];
  List<String> _selectedMemberIds = [];

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    try {
      final members = await _firestoreService.getMembersStream(widget.tenantId).first;
      final active = members.where((m) => m.isActive).toList();
      if (mounted) {
        setState(() {
          _activeMembers = active;
          _selectedMemberIds = active.map((m) => m.id).toList();
          _isLoadingMembers = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isLoadingMembers = false);
      }
    }
  }

  Future<void> _createArisan() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedMemberIds.length < 2) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Minimal pilih 2 peserta arisan')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final arisan = ArisanModel(
        id: '',
        tenantId: widget.tenantId,
        name: _nameController.text.trim(),
        amount: double.parse(_amountController.text.trim()),
        frequency: _frequency,
        memberIds: _selectedMemberIds,
        status: ArisanStatus.active,
        rounds: [],
        startDate: DateTime.now(),
        createdAt: DateTime.now(),
      );

      await _firestoreService.createArisan(widget.tenantId, arisan);
      await AdService.instance.showInterstitialAd();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Arisan baru berhasil dibuat!'),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal membuat arisan: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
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

          // Modal Header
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
                    Icons.card_giftcard_rounded,
                    color: Colors.white,
                    size: 22.sp,
                  ),
                ),
                SizedBox(width: 14.w),
                Expanded(
                  child: Text(
                    'Buat Arisan Baru',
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

          // Body Form
          Flexible(
            child: _isLoadingMembers
                ? Padding(
                    padding: EdgeInsets.symmetric(vertical: 48.h),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        CircularProgressIndicator(color: primaryColor),
                        SizedBox(height: 16.h),
                        Text('Memuat daftar anggota...', style: TextStyle(color: Colors.grey[500])),
                      ],
                    ),
                  )
                : _activeMembers.isEmpty
                    ? Padding(
                        padding: EdgeInsets.all(32.w),
                        child: Text(
                          'Tidak ada anggota aktif. Harap tambahkan anggota terlebih dahulu.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: Colors.grey[500], fontSize: 14.sp),
                        ),
                      )
                    : SingleChildScrollView(
                        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 24.h),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Arisan Name Field
                              _buildSectionLabel('Nama Arisan', isRequired: true, icon: Icons.casino_rounded),
                              SizedBox(height: 8.h),
                              TextFormField(
                                controller: _nameController,
                                validator: (val) => val == null || val.trim().isEmpty ? 'Nama arisan wajib diisi' : null,
                                style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w600),
                                decoration: InputDecoration(
                                  hintText: 'Contoh: Arisan Bulanan RT 05',
                                  hintStyle: TextStyle(fontSize: 13.5.sp, color: Colors.grey, fontWeight: FontWeight.normal),
                                  prefixIcon: Icon(Icons.drive_file_rename_outline_rounded, color: primaryColor, size: 20.sp),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                                ),
                              ),
                              SizedBox(height: 18.h),

                              // Amount Field
                              _buildSectionLabel('Nominal Tagihan Per Anggota', isRequired: true, icon: Icons.payments_rounded),
                              SizedBox(height: 8.h),
                              TextFormField(
                                controller: _amountController,
                                keyboardType: TextInputType.number,
                                validator: (val) {
                                  if (val == null || val.trim().isEmpty) return 'Nominal tagihan wajib diisi';
                                  final num = double.tryParse(val.trim());
                                  if (num == null || num <= 0) return 'Nominal harus berupa angka lebih dari 0';
                                  return null;
                                },
                                style: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.w600),
                                decoration: InputDecoration(
                                  hintText: '0',
                                  prefixText: 'Rp ',
                                  prefixStyle: TextStyle(fontSize: 14.5.sp, fontWeight: FontWeight.bold, color: primaryColor),
                                  hintStyle: TextStyle(fontSize: 13.5.sp, color: Colors.grey),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                                ),
                              ),
                              SizedBox(height: 18.h),

                              // Frequency Dropdown
                              _buildSectionLabel('Frekuensi Pengundian', isRequired: true, icon: Icons.calendar_month_rounded),
                              SizedBox(height: 8.h),
                              DropdownButtonFormField<String>(
                                value: _frequency,
                                decoration: InputDecoration(
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16.r), borderSide: BorderSide.none),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                                  prefixIcon: Icon(Icons.access_time_filled_rounded, color: primaryColor, size: 20.sp),
                                ),
                                dropdownColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                items: const [
                                  DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                                  DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                                ],
                                onChanged: (val) {
                                  if (val != null) setState(() => _frequency = val);
                                },
                              ),
                              SizedBox(height: 22.h),

                              // Select Members Header Row
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: _buildSectionLabel(
                                      'Pilih Peserta (${_selectedMemberIds.length}/${_activeMembers.length})',
                                      isRequired: true,
                                      icon: Icons.people_alt_rounded,
                                    ),
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      TextButton(
                                        onPressed: () {
                                          setState(() {
                                            _selectedMemberIds = _activeMembers.map((m) => m.id).toList();
                                          });
                                        },
                                        style: TextButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 4.w), minimumSize: Size.zero),
                                        child: Text('Semua', style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.bold, color: primaryColor)),
                                      ),
                                      SizedBox(width: 2.w),
                                      TextButton(
                                        onPressed: () {
                                          setState(() => _selectedMemberIds.clear());
                                        },
                                        style: TextButton.styleFrom(padding: EdgeInsets.symmetric(horizontal: 4.w), minimumSize: Size.zero),
                                        child: Text('Kosongkan', style: TextStyle(fontSize: 12.sp, color: Colors.red.shade400)),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                              SizedBox(height: 8.h),

                              // Search Members Field
                              TextField(
                                controller: _searchController,
                                style: TextStyle(fontSize: 13.5.sp),
                                decoration: InputDecoration(
                                  hintText: 'Cari nama anggota...',
                                  hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey),
                                  prefixIcon: Icon(Icons.search_rounded, size: 18.sp, color: Colors.grey),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r), borderSide: BorderSide.none),
                                  filled: true,
                                  fillColor: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  contentPadding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                                ),
                                onChanged: (v) => setState(() {}),
                              ),
                              SizedBox(height: 10.h),

                              // Member List Scroll View Container
                              Container(
                                height: 200.h,
                                decoration: BoxDecoration(
                                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                                  borderRadius: BorderRadius.circular(16.r),
                                  border: Border.all(color: isDark ? Colors.white10 : Colors.grey.shade200),
                                ),
                                child: () {
                                  final filtered = _activeMembers.where((m) {
                                    final query = _searchController.text.toLowerCase();
                                    return m.name.toLowerCase().contains(query) ||
                                           (m.phone?.toLowerCase().contains(query) ?? false);
                                  }).toList();

                                  if (filtered.isEmpty) {
                                    return Center(
                                      child: Text(
                                        'Tidak ada anggota ditemukan',
                                        style: TextStyle(color: Colors.grey[500], fontSize: 13.sp),
                                      ),
                                    );
                                  }

                                  return ListView.separated(
                                    padding: EdgeInsets.symmetric(vertical: 4.h),
                                    itemCount: filtered.length,
                                    separatorBuilder: (context, index) => Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: isDark ? Colors.white.withOpacity(0.05) : Colors.grey.shade100,
                                    ),
                                    itemBuilder: (context, index) {
                                      final member = filtered[index];
                                      final isSelected = _selectedMemberIds.contains(member.id);
                                      return CheckboxListTile(
                                        value: isSelected,
                                        activeColor: primaryColor,
                                        dense: true,
                                        checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4.r)),
                                        title: Text(
                                          member.name,
                                          style: TextStyle(
                                            fontSize: 13.5.sp,
                                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                            color: isDark ? Colors.white : const Color(0xFF0F172A),
                                          ),
                                        ),
                                        subtitle: Text(
                                          member.phone ?? '-',
                                          style: TextStyle(fontSize: 11.5.sp, color: Colors.grey),
                                        ),
                                        onChanged: (val) {
                                          setState(() {
                                            if (val == true) {
                                              _selectedMemberIds.add(member.id);
                                            } else {
                                              _selectedMemberIds.remove(member.id);
                                            }
                                          });
                                        },
                                      );
                                    },
                                  );
                                }(),
                              ),
                              SizedBox(height: 28.h),

                              // Gradient Submit Button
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
                                  onPressed: _isLoading ? null : _createArisan,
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
                                            Icon(Icons.add_circle_outline_rounded, color: Colors.white, size: 20.sp),
                                            SizedBox(width: 8.w),
                                            Text(
                                              'Buat Arisan Sekarang',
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
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16.sp, color: AppTheme.primaryColor),
        SizedBox(width: 6.w),
        Flexible(
          child: Text(
            title,
            style: TextStyle(
              fontSize: 13.5.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white70 : const Color(0xFF334155),
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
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
