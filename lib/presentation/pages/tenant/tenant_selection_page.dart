import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:go_router/go_router.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class TenantSelectionPage extends StatefulWidget {
  const TenantSelectionPage({super.key});

  @override
  State<TenantSelectionPage> createState() => _TenantSelectionPageState();
}

class _TenantSelectionPageState extends State<TenantSelectionPage> {
  final _firestoreService = FirestoreService();
  
  @override
  void initState() {
    super.initState();
    _checkAutoRedirect();
  }

  Future<void> _checkAutoRedirect() async {
    // Check if user has a previously selected tenant
    // If so, go straight to dashboard
    try {
      final prefs = await SharedPreferences.getInstance();
      final lastTenantId = prefs.getString('selected_tenant_id');
      
      if (lastTenantId != null && mounted) {
        // Optional: Verify if user involves in this tenant?
        // For speed, we just trust prefs and let Dashboard handle validation/fallback
        // (Dashboard already has logic to fallback if tenant invalid)
        context.go('/dashboard'); 
      }
    } catch (e) {
      print('Auto-redirect error: $e');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Pilih Paguyuban'),
        actions: [
          IconButton(
            icon: const Icon(Icons.logout),
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              if (mounted) context.go('/login');
            },
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 20.h),
              // Header
              Icon(
                Icons.groups_rounded,
                size: 64.sp,
                color: AppTheme.primaryColor,
              ),
              SizedBox(height: 16.h),
              Text(
                'Selamat Datang!',
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 8.h),
              Text(
                'Buat paguyuban baru atau gabung dengan yang sudah ada',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Theme.of(context).textTheme.bodySmall?.color,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 32.h),
              
              // Create New
              _OptionCard(
                icon: Icons.add_circle_outline,
                title: 'Buat Paguyuban Baru',
                subtitle: 'Jadilah ketua dan undang anggota',
                color: AppTheme.primaryColor,
                onTap: () => _showCreateDialog(context),
              ),
              SizedBox(height: 12.h),
              
              // Join Existing
              _OptionCard(
                icon: Icons.group_add_outlined,
                title: 'Gabung Paguyuban',
                subtitle: 'Masukkan kode undangan',
                color: AppTheme.secondaryColor,
                onTap: () => _showJoinDialog(context),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }

  void _showCreateDialog(BuildContext context) {
    final nameController = TextEditingController();
    final amountController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;
    String frequency = 'monthly';
    int? selectedMonth; // For yearly

    final monthNames = [
      'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
      'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
    ];

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Buat Paguyuban'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameController,
                    decoration: const InputDecoration(
                      labelText: 'Nama Paguyuban',
                      prefixIcon: Icon(Icons.groups),
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                  ),
                  SizedBox(height: 16.h),
                  TextFormField(
                    controller: amountController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Nominal Iuran',
                      prefixIcon: Icon(Icons.payments),
                      prefixText: 'Rp ',
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                  ),
                  SizedBox(height: 16.h),
                  DropdownButtonFormField<String>(
                    value: frequency,
                    decoration: const InputDecoration(
                      labelText: 'Frekuensi Iuran',
                      prefixIcon: Icon(Icons.calendar_today),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                      DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                      DropdownMenuItem(value: 'yearly', child: Text('Tahunan')),
                    ],
                    onChanged: (v) => setDialogState(() {
                      frequency = v!;
                      // Reset month if not yearly, or init if yearly
                      if (frequency == 'yearly') {
                        selectedMonth = 1; // Default Jan
                      } else {
                        selectedMonth = null;
                      }
                    }),
                  ),
                  if (frequency == 'yearly') ...[
                    SizedBox(height: 16.h),
                    DropdownButtonFormField<int>(
                      value: selectedMonth,
                      decoration: const InputDecoration(
                        labelText: 'Bulan Jatuh Tempo',
                        prefixIcon: Icon(Icons.date_range),
                      ),
                      items: List.generate(12, (index) {
                        return DropdownMenuItem(
                          value: index + 1,
                          child: Text(monthNames[index]),
                        );
                      }),
                      onChanged: (v) => setDialogState(() => selectedMonth = v),
                    ),
                  ],
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () async {
                      if (formKey.currentState!.validate()) {
                        setDialogState(() => isLoading = true);
                        
                        try {
                          final user = FirebaseAuth.instance.currentUser!;
                          
                          int dueDay;
                          if (frequency == 'monthly') {
                            dueDay = 10;
                          } else if (frequency == 'weekly') {
                            dueDay = 1; // Monday
                          } else {
                            dueDay = 1; // Yearly default date 1st
                          }

                          final tenant = TenantModel(
                            id: '',
                            name: nameController.text.trim(),
                            createdBy: user.uid,
                            createdAt: DateTime.now(),
                            config: TenantConfig(
                              contributionAmount: double.parse(amountController.text),
                              contributionFrequency: frequency,
                              contributionDueDay: dueDay,
                              contributionDueMonth: selectedMonth,
                              hasArisan: true,
                            ),
                          );
                          
                          final createdTenant = await _firestoreService.createTenant(tenant);
                          
                          // Create user as ketua
                          await _firestoreService.createUserFromAuth(
                            createdTenant.id,
                            user,
                            'ketua',
                          );
                          
                          if (mounted) {
                            Navigator.pop(context);
                            context.go('/dashboard');
                          }
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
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
        ),
      ),
    );
  }

  void _showJoinDialog(BuildContext context) {
    final codeController = TextEditingController();
    final phoneController = TextEditingController();
    final formKey = GlobalKey<FormState>();
    bool isLoading = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Gabung Paguyuban'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Masukkan kode paguyuban dan nomor telepon yang terdaftar',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                  ),
                  SizedBox(height: 16.h),
                  TextFormField(
                    controller: codeController,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Kode Paguyuban',
                      prefixIcon: Icon(Icons.key),
                      hintText: 'Contoh: ABC123',
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                  ),
                  SizedBox(height: 12.h),
                  TextFormField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Nomor Telepon',
                      prefixIcon: Icon(Icons.phone),
                      hintText: '08xxxxxxxxxx',
                    ),
                    validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    'Nomor telepon harus sama dengan yang didaftarkan oleh admin',
                    style: TextStyle(fontSize: 11.sp, color: Colors.grey, fontStyle: FontStyle.italic),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(context),
              child: const Text('Batal'),
            ),
            ElevatedButton(
              onPressed: isLoading
                  ? null
                  : () async {
                      if (formKey.currentState!.validate()) {
                        setDialogState(() => isLoading = true);
                        
                        try {
                          final tenantId = codeController.text.trim();
                          final phone = phoneController.text.trim();
                          final tenant = await _firestoreService.getTenant(tenantId);
                          
                          if (tenant == null) {
                            throw 'Kode paguyuban tidak ditemukan';
                          }
                          
                          final user = FirebaseAuth.instance.currentUser!;
                          
                          // Check if phone matches existing member
                          final matchedMember = await _firestoreService.findMemberByPhone(tenantId, phone);
                          
                          if (matchedMember != null) {
                            // Phone matches - auto link and set active
                            await _firestoreService.createUserFromAuth(tenantId, user, 'anggota');
                            await _firestoreService.linkUserToMember(tenantId, user.uid, matchedMember.id);
                            
                            if (mounted) {
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Selamat datang, ${matchedMember.name}!'),
                                  backgroundColor: AppTheme.successColor,
                                ),
                              );
                              context.go('/dashboard');
                            }
                    } else {
                            // No match - create pending user
                            await _firestoreService.createUserFromAuthPending(tenantId, user, phone);
                            
                            if (mounted) {
                              Navigator.pop(context);
                              _showPendingDialog(context, tenantId, user.uid);
                            }
                          }
                        } catch (e) {
                          setDialogState(() => isLoading = false);
                          ScaffoldMessenger.of(context).showSnackBar(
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
                  : const Text('Gabung'),
            ),
          ],
        ),
      ),
    );
  }

  void _showPendingDialog(BuildContext context, String tenantId, String userId) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => StreamBuilder<UserModel?>(
        stream: _firestoreService.getUserStream(tenantId, userId),
        builder: (context, snapshot) {
          // Auto-redirect if active
          if (snapshot.hasData && snapshot.data?.status == UserStatus.active) {
            // Use post frame callback to avoid setState during build
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (context.mounted) {
                Navigator.pop(context); // Close dialog
                context.go('/dashboard');
              }
            });
          }
           // Auto-logout if rejected
          if (snapshot.hasData && snapshot.data?.status == UserStatus.rejected) {
             WidgetsBinding.instance.addPostFrameCallback((_) async {
               if (context.mounted) {
                 await FirebaseAuth.instance.signOut();
                 Navigator.pop(context);
                 context.go('/login');
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Pendaftaran Anda ditolak.')),
                  );
               }
             });
          }

          return AlertDialog(
            icon: Icon(Icons.hourglass_top, size: 48.sp, color: Colors.orange),
            title: const Text('Menunggu Persetujuan'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Nomor telepon Anda tidak ditemukan dalam daftar anggota.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 14.sp),
                ),
                SizedBox(height: 12.h),
                Text(
                  'Pendaftaran Anda akan ditinjau oleh admin. Silakan tunggu persetujuan.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 13.sp, color: Colors.grey),
                ),
                if (snapshot.connectionState == ConnectionState.waiting)
                  Padding(
                    padding: EdgeInsets.only(top: 16.h),
                    child: const SizedBox(
                      width: 20, 
                      height: 20, 
                      child: CircularProgressIndicator(strokeWidth: 2)
                    ),
                  ),
              ],
            ),
            actions: [
              ElevatedButton(
                onPressed: () async {
                  await FirebaseAuth.instance.signOut();
                  if (mounted) {
                    Navigator.pop(context);
                    context.go('/login');
                  }
                },
                child: const Text('Batal & Logout'),
              ),
            ],
          );
        }
      ),
    );
  }
}

class _OptionCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  const _OptionCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16.r),
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Icon(icon, color: color, size: 32.sp),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Theme.of(context).textTheme.bodySmall?.color,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey),
            ],
          ),
        ),
      ),
    );
  }
}
