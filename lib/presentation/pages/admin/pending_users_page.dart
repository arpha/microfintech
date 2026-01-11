import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/member_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class PendingUsersPage extends StatefulWidget {
  const PendingUsersPage({super.key});

  @override
  State<PendingUsersPage> createState() => _PendingUsersPageState();
}

class _PendingUsersPageState extends State<PendingUsersPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;

  @override
  void initState() {
    super.initState();
    _loadTenantId();
  }

  Future<void> _loadTenantId() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final tenantId = await _firestoreService.getUserTenantId(uid);
      if (mounted) {
        setState(() => _tenantId = tenantId);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Persetujuan Member'),
      ),
      body: StreamBuilder<List<UserModel>>(
        stream: _firestoreService.getPendingUsersStream(_tenantId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          final pendingUsers = snapshot.data ?? [];

          if (pendingUsers.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle_outline, size: 64.sp, color: Colors.grey),
                  SizedBox(height: 16.h),
                  Text(
                    'Tidak ada pendaftaran menunggu',
                    style: TextStyle(fontSize: 16.sp, color: Colors.grey),
                  ),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: EdgeInsets.all(16.w),
            itemCount: pendingUsers.length,
            itemBuilder: (context, index) {
              final user = pendingUsers[index];
              return _PendingUserCard(
                user: user,
                onApprove: () => _showApproveDialog(user),
                onReject: () => _handleReject(user),
              );
            },
          );
        },
      ),
    );
  }

  void _showApproveDialog(UserModel user) async {
    // Fetch available members to link
    final members = await _firestoreService.getMembersStream(_tenantId!).first;
    final unlinkedMembers = members.where((m) => m.linkedUserId == null).toList();

    if (!mounted) return;

    String? selectedMemberId;
    bool createNew = unlinkedMembers.isEmpty;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Setujui Pendaftaran'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _InfoRow('Email', user.email),
              _InfoRow('Telepon', user.phone ?? '-'),
              SizedBox(height: 16.h),
              const Text('Hubungkan dengan data anggota:', style: TextStyle(fontWeight: FontWeight.w500)),
              SizedBox(height: 8.h),
              if (unlinkedMembers.isEmpty)
                Text('Tidak ada anggota yang bisa dihubungkan. Akan dibuat anggota baru.', 
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey, fontStyle: FontStyle.italic))
              else
                Column(
                  children: [
                    RadioListTile<bool>(
                      title: const Text('Buat anggota baru'),
                      value: true,
                      groupValue: createNew,
                      onChanged: (v) => setDialogState(() => createNew = true),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                    RadioListTile<bool>(
                      title: const Text('Hubungkan dengan anggota existing'),
                      value: false,
                      groupValue: createNew,
                      onChanged: (v) => setDialogState(() => createNew = false),
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                    ),
                    if (!createNew)
                      DropdownButtonFormField<String>(
                        value: selectedMemberId,
                        decoration: const InputDecoration(labelText: 'Pilih Anggota'),
                        items: unlinkedMembers.map((m) => DropdownMenuItem(
                          value: m.id,
                          child: Text(m.name),
                        )).toList(),
                        onChanged: (v) => setDialogState(() => selectedMemberId = v),
                      ),
                  ],
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _handleApprove(user, createNew ? null : selectedMemberId, createNew);
              },
              child: const Text('Setujui'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _handleApprove(UserModel user, String? memberId, bool createNew) async {
    try {
      if (createNew) {
        // Create new member and link
        final newMember = MemberModel(
          id: '',
          name: user.name,
          phone: user.phone,
          tenantId: _tenantId!,
          joinedAt: DateTime.now(),
        );
        final created = await _firestoreService.createMember(_tenantId!, newMember);
        await _firestoreService.approveUser(_tenantId!, user.id, linkToMemberId: created.id);
      } else if (memberId != null) {
        // Link to existing member
        await _firestoreService.approveUser(_tenantId!, user.id, linkToMemberId: memberId);
      } else {
        await _firestoreService.approveUser(_tenantId!, user.id);
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${user.email} disetujui'), backgroundColor: AppTheme.successColor),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    }
  }

  Future<void> _handleReject(UserModel user) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Tolak Pendaftaran?'),
        content: Text('Pendaftaran ${user.email} akan ditolak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Batal')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Tolak'),
          ),
        ],
      ),
    );

    if (confirm == true) {
      try {
        await _firestoreService.rejectUser(_tenantId!, user.id);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Pendaftaran ditolak')),
          );
        }
      } catch (e) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: $e')));
        }
      }
    }
  }
}

class _PendingUserCard extends StatelessWidget {
  final UserModel user;
  final VoidCallback onApprove;
  final VoidCallback onReject;

  const _PendingUserCard({required this.user, required this.onApprove, required this.onReject});

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: EdgeInsets.only(bottom: 12.h),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: Colors.orange.withValues(alpha: 0.1),
                  child: const Icon(Icons.person_add, color: Colors.orange),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(user.name, style: TextStyle(fontWeight: FontWeight.w600, fontSize: 15.sp)),
                      Text(user.email, style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                    ],
                  ),
                ),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.orange.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text('Pending', style: TextStyle(fontSize: 11.sp, color: Colors.orange, fontWeight: FontWeight.w500)),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            _InfoRow('Telepon', user.phone ?? '-'),
            _InfoRow('Daftar', _formatDate(user.createdAt)),
            SizedBox(height: 12.h),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: onReject,
                    style: OutlinedButton.styleFrom(foregroundColor: Colors.red),
                    child: const Text('Tolak'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: onApprove,
                    style: ElevatedButton.styleFrom(backgroundColor: AppTheme.successColor),
                    child: const Text('Setujui'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year}';
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;

  const _InfoRow(this.label, this.value);

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 2.h),
      child: Row(
        children: [
          SizedBox(width: 80.w, child: Text(label, style: TextStyle(fontSize: 12.sp, color: Colors.grey))),
          Expanded(child: Text(value, style: TextStyle(fontSize: 13.sp))),
        ],
      ),
    );
  }
}
