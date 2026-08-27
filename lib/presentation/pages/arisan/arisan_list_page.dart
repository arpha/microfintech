import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/arisan_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:microfintech/services/ad_service.dart';

import 'package:microfintech/presentation/pages/arisan/create_arisan_dialog.dart';

class ArisanListPage extends StatefulWidget {
  const ArisanListPage({super.key});

  @override
  State<ArisanListPage> createState() => _ArisanListPageState();
}

class _ArisanListPageState extends State<ArisanListPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;
  UserModel? _currentUser;
  RoleService? _roleService;

  @override
  void initState() {
    super.initState();
    _loadTenantId();
  }

  Future<void> _loadTenantId() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final prefs = await SharedPreferences.getInstance();
      String? tenantId = prefs.getString('selected_tenant_id');
      
      // Get tenantId from Firestore if not in prefs
      if (tenantId == null) {
        tenantId = await _firestoreService.getUserTenantId(uid);
      }
      
      UserModel? user;
      if (tenantId != null) {
        // High Priority: Load user for the SPECIFIC tenant
        user = await _firestoreService.getUser(tenantId, uid);
      }
      
      // Low Priority Fallback: find user in any tenant
      user ??= await _firestoreService.findUserByUid(uid);
      
      if (mounted) {
        setState(() {
          _currentUser = user;
          _tenantId = tenantId;
          if (user != null) {
            _roleService = RoleService(user);
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _roleService?.isAdmin ?? false;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(isAdmin ? 'Arisan Grup' : 'Status Arisan Saya'),
        centerTitle: true,
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateArisanDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Buat Arisan'),
              backgroundColor: AppTheme.primaryColor,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
            )
          : null,
      body: Stack(
        children: [
          // Background Header Gradient
          Container(
            height: 180.h,
            width: double.infinity,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  AppTheme.primaryColor,
                  AppTheme.primaryColor.withValues(alpha: 0.8),
                ],
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
              ),
              borderRadius: BorderRadius.vertical(
                bottom: Radius.circular(32.r),
              ),
            ),
            child: Stack(
              children: [
                Positioned(
                  top: -40.h,
                  right: -40.w,
                  child: Container(
                    width: 150.w,
                    height: 150.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withValues(alpha: 0.05),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30.h,
                  left: 24.w,
                  child: Opacity(
                    opacity: 0.1,
                    child: Icon(Icons.casino_rounded, size: 80.sp, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            child: _tenantId == null
                ? const Center(child: CircularProgressIndicator())
                : StreamBuilder<List<ArisanModel>>(
                    stream: _firestoreService.getArisanStream(_tenantId!),
                    builder: (context, snapshot) {
                      if (snapshot.connectionState == ConnectionState.waiting) {
                        return const Center(child: CircularProgressIndicator());
                      }

                      if (snapshot.hasError) {
                        return Center(child: Text('Error: ${snapshot.error}'));
                      }

                      final arisanList = snapshot.data ?? [];

                      if (arisanList.isEmpty) {
                        return _buildEmptyState();
                      }

                      final activeList = arisanList.where((a) => a.status == ArisanStatus.active).toList();
                      final completedList = arisanList.where((a) => a.status == ArisanStatus.completed).toList();

                      // Build a list of widgets with section headers
                      final List<Widget> items = [];

                      // Active Section
                      if (activeList.isNotEmpty) {
                        items.add(_buildSectionHeader(
                          icon: Icons.casino_rounded,
                          title: 'Arisan Aktif',
                          count: activeList.length,
                          color: AppTheme.primaryColor,
                          isDark: isDark,
                        ));
                        for (int i = 0; i < activeList.length; i++) {
                          items.add(_ArisanCard(
                            arisan: activeList[i],
                            onDraw: isAdmin ? () => _showDrawDialog(activeList[i]) : null,
                            onDetail: () => _showArisanDetail(activeList[i]),
                          ));
                          // Inject ad every 3 active items
                          if ((i + 1) % 3 == 0 && i < activeList.length - 1) {
                            items.add(Padding(
                              padding: EdgeInsets.only(bottom: 20.h),
                              child: NativeAdWidget(),
                            ));
                          }
                        }
                      }

                      // Completed/History Section
                      if (completedList.isNotEmpty) {
                        // Ad between sections
                        if (activeList.isNotEmpty) {
                          items.add(Padding(
                            padding: EdgeInsets.only(bottom: 16.h),
                            child: NativeAdWidget(),
                          ));
                        }
                        items.add(_buildSectionHeader(
                          icon: Icons.history_rounded,
                          title: 'Histori Arisan',
                          count: completedList.length,
                          color: Colors.grey,
                          isDark: isDark,
                        ));
                        for (int i = 0; i < completedList.length; i++) {
                          items.add(_ArisanCard(
                            arisan: completedList[i],
                            onDraw: null,
                            onDetail: () => _showArisanDetail(completedList[i]),
                          ));
                        }
                      }

                      return ListView(
                        padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 80.h),
                        children: items,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Center(
      child: Container(
        padding: EdgeInsets.all(32.w),
        margin: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.white,
          borderRadius: BorderRadius.circular(32.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.03),
              blurRadius: 20,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: AppTheme.primaryColor.withValues(alpha: 0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.casino_rounded,
                size: 64.sp,
                color: AppTheme.primaryColor,
              ),
            ),
            SizedBox(height: 24.h),
            Text(
              'Belum ada arisan',
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: isDark ? Colors.white : const Color(0xFF1E293B),
              ),
            ),
            SizedBox(height: 12.h),
            Text(
              'Grup Anda belum memulai arisan.\nTekan tombol di bawah untuk membuat yang pertama!',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[500],
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
  Widget _buildSectionHeader({
    required IconData icon,
    required String title,
    required int count,
    required Color color,
    required bool isDark,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h, top: 8.h),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(icon, size: 18.sp, color: color),
          ),
          SizedBox(width: 12.w),
          Text(
            title,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: isDark ? Colors.white : const Color(0xFF1E293B),
            ),
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              '$count',
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _showCreateArisanDialog() {
    if (_tenantId == null) return;
    CreateArisanDialog.show(context, tenantId: _tenantId!);
  }

  void _showDrawDialog(ArisanModel arisan) {
    bool isLoadingMembers = true;
    bool isDrawing = false;
    MemberModel? winner;
    List<MemberModel> eligibleMembers = [];
    List<MemberModel> allMembers = [];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          final isDark = Theme.of(context).brightness == Brightness.dark;

          if (isLoadingMembers) {
            _firestoreService.getMembersStream(_tenantId!).first.then((members) {
              final winnerIds = arisan.rounds.map((r) => r.winnerId).toSet();
              final eligible = members
                  .where((m) => arisan.memberIds.contains(m.id) && !winnerIds.contains(m.id))
                  .toList();
              setDialogState(() {
                allMembers = members;
                eligibleMembers = eligible;
                isLoadingMembers = false;
              });
            }).catchError((e) {
              setDialogState(() => isLoadingMembers = false);
            });
          }
          
          return Dialog(
            backgroundColor: Colors.transparent,
            child: Container(
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                borderRadius: BorderRadius.circular(32.r),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          'Undian ${arisan.name}',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white : const Color(0xFF1E293B),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      IconButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        icon: const Icon(Icons.close_rounded),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                      ),
                    ],
                  ),
                  SizedBox(height: 24.h),
                  if (isLoadingMembers)
                    const CircularProgressIndicator()
                  else if (eligibleMembers.isEmpty)
                    Text('Semua peserta sudah menang!', style: TextStyle(color: Colors.grey[500]))
                  else if (winner == null)
                    Column(
                      children: [
                        Container(
                          padding: EdgeInsets.all(20.w),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryColor.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.casino_rounded, size: 48.sp, color: AppTheme.primaryColor),
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          'Putaran ke-${arisan.rounds.length + 1}',
                          style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                        ),
                        SizedBox(height: 8.h),
                        Text(
                          '${eligibleMembers.length} peserta tersisa',
                          style: TextStyle(fontSize: 14.sp, color: Colors.grey),
                        ),
                        if (isDrawing) ...[
                          SizedBox(height: 24.h),
                          const CircularProgressIndicator(),
                          SizedBox(height: 12.h),
                          const Text('Mengundi pemenang...'),
                        ] else ...[
                          SizedBox(height: 32.h),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton(
                              onPressed: () async {
                                setDialogState(() => isDrawing = true);
                                await Future.delayed(const Duration(seconds: 3));
                                
                                final random = Random();
                                final winnerIndex = random.nextInt(eligibleMembers.length);
                                final selectedWinner = eligibleMembers[winnerIndex];
                                
                                try {
                                  final newRound = ArisanRound(
                                    roundNumber: arisan.rounds.length + 1,
                                    winnerId: selectedWinner.id,
                                    winnerName: selectedWinner.name,
                                    drawDate: DateTime.now(),
                                    isCompleted: true,
                                    payments: arisan.memberIds.map((id) {
                                      final member = allMembers.firstWhere((m) => m.id == id);
                                      return ArisanPayment(
                                        memberId: id,
                                        memberName: member.name,
                                        isPaid: false,
                                      );
                                    }).toList(),
                                  );
                                  
                                  final updatedRounds = [...arisan.rounds, newRound];
                                  final updatedArisan = ArisanModel(
                                    id: arisan.id,
                                    name: arisan.name,
                                    tenantId: arisan.tenantId,
                                    amount: arisan.amount,
                                    frequency: arisan.frequency,
                                    memberIds: arisan.memberIds,
                                    rounds: updatedRounds,
                                    status: updatedRounds.length >= arisan.memberIds.length
                                        ? ArisanStatus.completed
                                        : ArisanStatus.active,
                                    startDate: arisan.startDate,
                                    endDate: updatedRounds.length >= arisan.memberIds.length
                                        ? DateTime.now()
                                        : null,
                                    createdAt: arisan.createdAt,
                                  );
                                  
                                  await _firestoreService.updateArisan(_tenantId!, updatedArisan);
                                  
                                  // Show Interstitial Ad upon successful drawing
                                  await AdService.instance.showInterstitialAd();
                                  
                                  setDialogState(() {
                                    isDrawing = false;
                                    winner = selectedWinner;
                                  });
                                } catch (e) {
                                  setDialogState(() => isDrawing = false);
                                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                                    SnackBar(content: Text('Error: $e')),
                                  );
                                }
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryColor,
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 16.h),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                              ),
                              child: const Text('MULAI MENGUNDI', style: TextStyle(fontWeight: FontWeight.bold)),
                            ),
                          ),
                        ],
                      ],
                    )
                  else
                    Column(
                      children: [
                        Icon(Icons.celebration_rounded, size: 64.sp, color: Colors.amber),
                        SizedBox(height: 16.h),
                        const Text('SELAMAT KEPADA', style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.w600, color: Colors.grey)),
                        SizedBox(height: 12.h),
                        Text(
                          winner!.name,
                          style: TextStyle(fontSize: 24.sp, fontWeight: FontWeight.bold, color: AppTheme.primaryColor),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 20.h),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
                          decoration: BoxDecoration(
                            color: AppTheme.successColor.withValues(alpha: 0.1),
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          child: Column(
                            children: [
                              Text('TOTAL HADIAH', style: TextStyle(fontSize: 10.sp, fontWeight: FontWeight.bold, color: AppTheme.successColor)),
                              Text(
                                'Rp ${_formatNumber(arisan.totalPot)}',
                                style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold, color: AppTheme.successColor),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 32.h),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF1E293B),
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                            ),
                            child: const Text('SELESAI'),
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showArisanDetail(ArisanModel arisan) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        maxChildSize: 0.9,
        minChildSize: 0.5,
        expand: false,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF0F172A) : Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(32.r)),
          ),
          child: Column(
            children: [
              SizedBox(height: 12.h),
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2.r)),
              ),
              Expanded(
                child: ListView(
                  controller: scrollController,
                  padding: EdgeInsets.all(24.w),
                  children: [
                    Text(
                      arisan.name,
                      style: TextStyle(fontSize: 22.sp, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 16.h),
                    Row(
                      children: [
                        _buildDetailChip(Icons.people_rounded, '${arisan.totalMembers} Peserta', isDark),
                        SizedBox(width: 8.w),
                        _buildDetailChip(Icons.payments_rounded, 'Rp ${_formatNumber(arisan.amount)}', isDark),
                      ],
                    ),
                    SizedBox(height: 16.h),
                    // Native Ad
                    NativeAdWidget(
                      height: 120.h,
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      'Riwayat Pemenang',
                      style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                    ),
                    SizedBox(height: 16.h),
                    if (arisan.rounds.isEmpty)
                      Center(
                        child: Padding(
                          padding: EdgeInsets.symmetric(vertical: 40.h),
                          child: Text('Belum ada pemenang', style: TextStyle(color: Colors.grey[500])),
                        ),
                      )
                    else
                      ...arisan.rounds.reversed.map((round) => Container(
                            margin: EdgeInsets.only(bottom: 12.h),
                            padding: EdgeInsets.all(16.w),
                            decoration: BoxDecoration(
                              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[50],
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(10.w),
                                  decoration: BoxDecoration(
                                    color: AppTheme.successColor.withValues(alpha: 0.1),
                                    shape: BoxShape.circle,
                                  ),
                                  child: Text(
                                    '${round.roundNumber}',
                                    style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.successColor),
                                  ),
                                ),
                                SizedBox(width: 16.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        round.winnerName,
                                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15.sp),
                                      ),
                                      Text(
                                        _formatDate(round.drawDate),
                                        style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  'Rp ${_formatNumber(arisan.totalPot)}',
                                  style: TextStyle(fontWeight: FontWeight.bold, color: AppTheme.successColor),
                                ),
                              ],
                            ),
                          )),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDetailChip(IconData icon, String label, bool isDark) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[100],
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16.sp, color: AppTheme.primaryColor),
          SizedBox(width: 8.w),
          Text(label, style: TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }

  String _formatNumber(double number) {
    return number.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }

  String _formatDate(DateTime date) {
    const months = ['Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni', 'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    String? hint,
    String? prefix,
    TextInputType? keyboardType,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w700,
            color: isDark ? Colors.white60 : Colors.black54,
            letterSpacing: 0.5,
          ),
        ),
        SizedBox(height: 8.h),
        TextFormField(
          controller: controller,
          keyboardType: keyboardType,
          style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: Icon(icon, color: AppTheme.primaryColor, size: 18.sp),
            prefixText: prefix,
            prefixStyle: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
            filled: true,
            isDense: true,
            fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide.none,
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 12.h),
          ),
          validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
        ),
      ],
    );
  }

  Widget _buildDropdown<T>({
    required T value,
    required String label,
    required IconData icon,
    required List<DropdownMenuItem<T>> items,
    required ValueChanged<T?> onChanged,
    required bool isDark,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: AppTheme.primaryColor, size: 16.sp),
            SizedBox(width: 8.w),
            Text(
              label,
              style: TextStyle(
                fontSize: 12.sp,
                fontWeight: FontWeight.w700,
                color: isDark ? Colors.white60 : Colors.black54,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        DropdownButtonFormField<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          style: TextStyle(fontSize: 14.sp, color: isDark ? Colors.white : Colors.black87),
          decoration: InputDecoration(
            filled: true,
            fillColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[50],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide.none,
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          ),
        ),
      ],
    );
  }
}

class _ArisanCard extends StatelessWidget {
  final ArisanModel arisan;
  final VoidCallback? onDraw;
  final VoidCallback onDetail;

  const _ArisanCard({required this.arisan, this.onDraw, required this.onDetail});

  @override
  Widget build(BuildContext context) {
    final isCompleted = arisan.status == ArisanStatus.completed;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: EdgeInsets.only(bottom: 20.h),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: BorderRadius.circular(28.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
        border: Border.all(
          color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[100]!,
          width: 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onDetail,
          borderRadius: BorderRadius.circular(28.r),
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: isCompleted
                            ? Colors.grey.withValues(alpha: 0.1)
                            : AppTheme.primaryColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      child: Icon(
                        Icons.casino_rounded,
                        color: isCompleted ? Colors.grey : AppTheme.primaryColor,
                        size: 24.sp,
                      ),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            arisan.name,
                            style: TextStyle(
                              fontSize: 17.sp,
                              fontWeight: FontWeight.bold,
                              color: isDark ? Colors.white : const Color(0xFF1E293B),
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Row(
                            children: [
                              Icon(Icons.calendar_today_rounded, size: 12.sp, color: Colors.grey),
                              SizedBox(width: 4.w),
                              Text(
                                '${arisan.frequency == 'monthly' ? 'Bulanan' : 'Mingguan'} • Rp ${_formatNumber(arisan.amount)}',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[500],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: isCompleted
                            ? Colors.grey.withValues(alpha: 0.1)
                            : AppTheme.successColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Text(
                        isCompleted ? 'SELESAI' : 'AKTIF',
                        style: TextStyle(
                          fontSize: 9.sp,
                          fontWeight: FontWeight.w800,
                          color: isCompleted ? Colors.grey : AppTheme.successColor,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                Row(
                  children: [
                    _buildStatItem(
                      icon: Icons.groups_rounded,
                      label: 'Peserta',
                      value: '${arisan.memberIds.length} Orang',
                      isDark: isDark,
                    ),
                    _buildStatItem(
                      icon: Icons.account_balance_wallet_rounded,
                      label: 'Total Pot',
                      value: 'Rp ${_formatNumber(arisan.totalPot)}',
                      isDark: isDark,
                      valueColor: AppTheme.primaryColor,
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                // Progress Bar Section
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Progress Putaran',
                          style: TextStyle(
                            fontSize: 11.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey,
                          ),
                        ),
                        Text(
                          '${arisan.rounds.length}/${arisan.totalMembers}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            fontWeight: FontWeight.bold,
                            color: isDark ? Colors.white70 : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 10.h),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10.r),
                      child: LinearProgressIndicator(
                        value: arisan.rounds.length / arisan.totalMembers,
                        backgroundColor: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[100],
                        valueColor: AlwaysStoppedAnimation<Color>(
                          isCompleted ? Colors.grey : AppTheme.primaryColor,
                        ),
                        minHeight: 8.h,
                      ),
                    ),
                  ],
                ),
                if (!isCompleted && onDraw != null) ...[
                  SizedBox(height: 20.h),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: onDraw,
                      icon: Icon(Icons.casino_rounded, size: 20.sp),
                      label: Text(
                        'MULAI UNDIAN',
                        style: TextStyle(fontSize: 13.sp, fontWeight: FontWeight.bold, letterSpacing: 1),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.primaryColor,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        elevation: 0,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
                      ),
                    ),
                  ),
                ],
                if (arisan.rounds.isNotEmpty) ...[
                  SizedBox(height: 16.h),
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: isDark ? Colors.white.withValues(alpha: 0.03) : Colors.amber.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(16.r),
                      border: Border.all(
                        color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.amber.withValues(alpha: 0.1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: BoxDecoration(
                            color: Colors.amber.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.workspace_premium_rounded, color: Colors.amber, size: 16.sp),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'PEMENANG TERAKHIR',
                                style: TextStyle(
                                  fontSize: 9.sp,
                                  fontWeight: FontWeight.w800,
                                  color: Colors.amber[700],
                                  letterSpacing: 0.5,
                                ),
                              ),
                              Text(
                                arisan.rounds.last.winnerName,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  color: isDark ? Colors.white : const Color(0xFF1E293B),
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios_rounded, size: 12.sp, color: Colors.grey[400]),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStatItem({
    required IconData icon,
    required String label,
    required String value,
    required bool isDark,
    Color? valueColor,
  }) {
    return Expanded(
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: isDark ? Colors.white.withValues(alpha: 0.05) : Colors.grey[50],
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Icon(icon, size: 18.sp, color: Colors.grey[600]),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: TextStyle(fontSize: 10.sp, color: Colors.grey, fontWeight: FontWeight.w600),
                ),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: valueColor ?? (isDark ? Colors.white : const Color(0xFF1E293B)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _formatNumber(double number) {
    return number.toStringAsFixed(0).replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]}.',
    );
  }
}
