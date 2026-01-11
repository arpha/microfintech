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
      final tenantId = await _firestoreService.getUserTenantId(uid);
      if (tenantId != null) {
        final user = await _firestoreService.getCurrentUser(tenantId, uid);
        if (mounted) {
          setState(() {
            _tenantId = tenantId;
            _currentUser = user;
            _roleService = RoleService(user);
          });
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isAdmin = _roleService?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(isAdmin ? 'Arisan' : 'Status Arisan Saya'),
      ),
      floatingActionButton: isAdmin
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateArisanDialog(),
              icon: const Icon(Icons.add),
              label: const Text('Buat Arisan'),
            )
          : null,
      body: _tenantId == null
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

                return ListView.builder(
                  padding: EdgeInsets.all(16.w),
                  itemCount: arisanList.length,
                  itemBuilder: (context, index) {
                    final arisan = arisanList[index];
                    return _ArisanCard(
                      arisan: arisan,
                      onDraw: isAdmin ? () => _showDrawDialog(arisan) : null,
                      onDetail: () => _showArisanDetail(arisan),
                    );
                  },
                );
              },
            ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.casino_outlined,
            size: 80.sp,
            color: Colors.grey.withValues(alpha: 0.5),
          ),
          SizedBox(height: 16.h),
          Text(
            'Belum ada arisan',
            style: TextStyle(fontSize: 18.sp, color: Colors.grey),
          ),
          SizedBox(height: 8.h),
          Text(
            'Tap tombol + untuk membuat arisan baru',
            style: TextStyle(fontSize: 14.sp, color: Colors.grey),
          ),
        ],
      ),
    );
  }

  void _showCreateArisanDialog() {
    if (_tenantId == null) return;
    
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    bool isLoadingMembers = true;
    String frequency = 'monthly';
    List<MemberModel> activeMembers = [];
    List<String> selectedMemberIds = [];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) {
          // Load members on first build
          if (isLoadingMembers && activeMembers.isEmpty) {
            _firestoreService.getMembersStream(_tenantId!).first.then((members) {
              final active = members.where((m) => m.isActive).toList();
              setDialogState(() {
                activeMembers = active;
                selectedMemberIds = active.map((m) => m.id).toList();
                isLoadingMembers = false;
              });
            }).catchError((e) {
              setDialogState(() => isLoadingMembers = false);
            });
          }
          
          if (isLoadingMembers) {
            return AlertDialog(
              title: const Text('Buat Arisan Baru'),
              content: SizedBox(
                height: 100,
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const CircularProgressIndicator(),
                      SizedBox(height: 16.h),
                      const Text('Memuat anggota...'),
                    ],
                  ),
                ),
              ),
            );
          }
          
          if (activeMembers.isEmpty) {
            return AlertDialog(
              title: const Text('Buat Arisan Baru'),
              content: const Text('Tidak ada anggota aktif. Tambahkan anggota terlebih dahulu.'),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('OK'),
                ),
              ],
            );
          }
          
          return AlertDialog(
            title: const Text('Buat Arisan Baru'),
            content: Form(
              key: formKey,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: 400, maxHeight: 400),
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Nama Arisan',
                          prefixIcon: Icon(Icons.casino),
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 12.h),
                      TextFormField(
                        controller: amountController,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Nominal per Periode',
                          prefixIcon: Icon(Icons.payments),
                          prefixText: 'Rp ',
                        ),
                        validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                      ),
                      SizedBox(height: 12.h),
                      DropdownButtonFormField<String>(
                        value: frequency,
                        decoration: const InputDecoration(
                          labelText: 'Frekuensi',
                          prefixIcon: Icon(Icons.calendar_month),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                          DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                        ],
                        onChanged: (v) => setDialogState(() => frequency = v!),
                      ),
                      SizedBox(height: 16.h),
                      Text(
                        'Peserta (${selectedMemberIds.length} orang)',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      ...activeMembers.map((member) {
                        final isSelected = selectedMemberIds.contains(member.id);
                        return CheckboxListTile(
                          title: Text(member.name, style: TextStyle(fontSize: 13.sp)),
                          value: isSelected,
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          onChanged: (v) {
                            setDialogState(() {
                              if (v == true) {
                                selectedMemberIds.add(member.id);
                              } else {
                                selectedMemberIds.remove(member.id);
                              }
                            });
                          },
                        );
                      }),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isLoading ? null : () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              ElevatedButton(
                onPressed: isLoading
                    ? null
                    : () async {
                        if (formKey.currentState!.validate()) {
                          if (selectedMemberIds.length < 2) {
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              const SnackBar(content: Text('Minimal 2 peserta')),
                            );
                            return;
                          }
                          setDialogState(() => isLoading = true);
                          try {
                            final arisan = ArisanModel(
                              id: '',
                              name: nameController.text.trim(),
                              tenantId: _tenantId!,
                              amount: double.parse(amountController.text),
                              frequency: frequency,
                              memberIds: selectedMemberIds,
                              rounds: [],
                              status: ArisanStatus.active,
                              startDate: DateTime.now(),
                              createdAt: DateTime.now(),
                            );
                            await _firestoreService.createArisan(_tenantId!, arisan);
                            if (mounted) {
                              Navigator.pop(dialogContext);
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(content: Text('Arisan berhasil dibuat')),
                              );
                            }
                          } catch (e) {
                            setDialogState(() => isLoading = false);
                            ScaffoldMessenger.of(dialogContext).showSnackBar(
                              SnackBar(content: Text('Error: $e')),
                            );
                          }
                        }
                      },
                child: isLoading
                    ? SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: const CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Buat'),
              ),
            ],
          );
        },
      ),
    );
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
          // Load members on first build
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
          
          if (isLoadingMembers) {
            return AlertDialog(
              title: Text('Undian ${arisan.name}'),
              content: const SizedBox(
                height: 80,
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          
          if (eligibleMembers.isEmpty) {
            return AlertDialog(
              title: Text('Undian ${arisan.name}'),
              content: const Text('Semua peserta sudah menang!'),
              actions: [
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('OK'),
                ),
              ],
            );
          }
          
          return AlertDialog(
            title: Text('Undian ${arisan.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (winner == null) ...[
                  Icon(
                    Icons.casino,
                    size: 60.sp,
                    color: AppTheme.primaryColor,
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    'Putaran ke-${arisan.currentRound}',
                    style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    '${eligibleMembers.length} peserta tersisa',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey),
                  ),
                  if (isDrawing) ...[
                    SizedBox(height: 16.h),
                    const CircularProgressIndicator(),
                    SizedBox(height: 8.h),
                    const Text('Mengundi...'),
                  ],
                ] else ...[
                  Icon(Icons.celebration, size: 60.sp, color: Colors.amber),
                  SizedBox(height: 16.h),
                  Text('🎉 Pemenang 🎉',
                      style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
                  SizedBox(height: 12.h),
                  CircleAvatar(
                    radius: 30.r,
                    backgroundColor: AppTheme.primaryColor.withValues(alpha: 0.1),
                    child: Text(
                      winner!.name[0].toUpperCase(),
                      style: TextStyle(
                        fontSize: 24.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.primaryColor,
                      ),
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(winner!.name,
                      style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.w600)),
                  SizedBox(height: 8.h),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: AppTheme.successColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Text(
                      'Rp ${_formatNumber(arisan.totalPot)}',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.successColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
            actions: [
              if (winner == null) ...[
                TextButton(
                  onPressed: isDrawing ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Batal'),
                ),
                ElevatedButton.icon(
                  onPressed: isDrawing
                      ? null
                      : () async {
                          setDialogState(() => isDrawing = true);
                          await Future.delayed(const Duration(seconds: 2));
                          
                          final random = Random();
                          final winnerIndex = random.nextInt(eligibleMembers.length);
                          final selectedWinner = eligibleMembers[winnerIndex];
                          
                          try {
                            final newRound = ArisanRound(
                              roundNumber: arisan.currentRound,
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
                  icon: const Icon(Icons.casino),
                  label: const Text('Undi Sekarang'),
                ),
              ] else
                ElevatedButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Tutup'),
                ),
            ],
          );
        },
      ),
    );
  }

  void _showArisanDetail(ArisanModel arisan) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.6,
        maxChildSize: 0.9,
        minChildSize: 0.4,
        expand: false,
        builder: (context, scrollController) => Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Text(arisan.name,
                  style: TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 8.h),
              Wrap(
                spacing: 8.w,
                children: [
                  _InfoChip('${arisan.totalMembers} Peserta', Icons.people),
                  _InfoChip('Rp ${_formatNumber(arisan.amount)}/org', Icons.payments),
                ],
              ),
              SizedBox(height: 16.h),
              Text('Riwayat Undian',
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
              SizedBox(height: 8.h),
              Expanded(
                child: arisan.rounds.isEmpty
                    ? const Center(child: Text('Belum ada undian', style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        controller: scrollController,
                        itemCount: arisan.rounds.length,
                        itemBuilder: (context, index) {
                          final round = arisan.rounds[arisan.rounds.length - 1 - index];
                          return Card(
                            margin: EdgeInsets.only(bottom: 8.h),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppTheme.successColor.withValues(alpha: 0.1),
                                child: Text('${round.roundNumber}',
                                    style: TextStyle(
                                        color: AppTheme.successColor, fontWeight: FontWeight.bold)),
                              ),
                              title: Text(round.winnerName,
                                  style: const TextStyle(fontWeight: FontWeight.w500)),
                              subtitle: Text(_formatDate(round.drawDate)),
                              trailing: Text('Rp ${_formatNumber(arisan.totalPot)}',
                                  style: TextStyle(
                                      color: AppTheme.successColor, fontWeight: FontWeight.bold)),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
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
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'Mei', 'Jun', 'Jul', 'Ags', 'Sep', 'Okt', 'Nov', 'Des'];
    return '${date.day} ${months[date.month - 1]} ${date.year}';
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
    
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: InkWell(
        onTap: onDetail,
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.all(16.w),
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
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Icon(
                      Icons.casino,
                      color: isCompleted ? Colors.grey : AppTheme.primaryColor,
                      size: 28.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(arisan.name,
                            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600)),
                        SizedBox(height: 4.h),
                        Text(
                          '${arisan.totalMembers} Peserta • ${arisan.frequency == 'monthly' ? 'Bulanan' : 'Mingguan'}',
                          style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: isCompleted
                          ? Colors.grey.withValues(alpha: 0.1)
                          : AppTheme.successColor.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      isCompleted ? 'Selesai' : 'Aktif',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: isCompleted ? Colors.grey : AppTheme.successColor,
                      ),
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Putaran', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                        Text('${arisan.rounds.length} / ${arisan.totalMembers}',
                            style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Total Pot', style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                        Text('Rp ${_formatNumber(arisan.totalPot)}',
                            style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.bold,
                                color: AppTheme.primaryColor)),
                      ],
                    ),
                  ),
                  if (!isCompleted && onDraw != null)
                    ElevatedButton.icon(
                      onPressed: onDraw,
                      icon: const Icon(Icons.casino, size: 18),
                      label: const Text('Undi'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppTheme.accentColor,
                        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      ),
                    ),
                ],
              ),
              if (arisan.rounds.isNotEmpty) ...[
                SizedBox(height: 12.h),
                const Divider(height: 1),
                SizedBox(height: 12.h),
                Text('Pemenang terakhir: ${arisan.rounds.last.winnerName}',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey)),
              ],
            ],
          ),
        ),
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

class _InfoChip extends StatelessWidget {
  final String label;
  final IconData icon;

  const _InfoChip(this.label, this.icon);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
      decoration: BoxDecoration(
        color: Colors.grey.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16.r),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 16.sp, color: Colors.grey),
          SizedBox(width: 4.w),
          Text(label, style: TextStyle(fontSize: 12.sp, color: Colors.grey[700])),
        ],
      ),
    );
  }
}
