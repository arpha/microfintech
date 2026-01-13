import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/tenant_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:firebase_auth/firebase_auth.dart';

class TenantSettingsPage extends StatefulWidget {
  const TenantSettingsPage({super.key});

  @override
  State<TenantSettingsPage> createState() => _TenantSettingsPageState();
}

class _TenantSettingsPageState extends State<TenantSettingsPage> {
  final _firestoreService = FirestoreService();
  final _formKey = GlobalKey<FormState>();
  
  String? _tenantId;
  TenantModel? _tenant;
  bool _isLoading = true;
  bool _isSaving = false;

  // Form controllers
  final _bankNameController = TextEditingController();
  final _bankAccountNoController = TextEditingController();
  final _bankAccountNameController = TextEditingController();
  final _contributionAmountController = TextEditingController();
  final _dueDayController = TextEditingController();
  
  String _selectedFrequency = 'monthly';
  int? _selectedMonth; // 1-12
  
  final _monthNames = [
    'Januari', 'Februari', 'Maret', 'April', 'Mei', 'Juni',
    'Juli', 'Agustus', 'September', 'Oktober', 'November', 'Desember'
  ];

  @override
  void initState() {
    super.initState();
    _loadTenant();
  }

  @override
  void dispose() {
    _bankNameController.dispose();
    _bankAccountNoController.dispose();
    _bankAccountNameController.dispose();
    _contributionAmountController.dispose();
    _dueDayController.dispose();
    super.dispose();
  }

  Future<void> _loadTenant() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final tenantId = await _firestoreService.getUserTenantId(uid);
      if (tenantId != null) {
        final tenant = await _firestoreService.getTenant(tenantId);
        if (mounted && tenant != null) {
          setState(() {
            _tenantId = tenantId;
            _tenant = tenant;
            _isLoading = false;
            
            // Populate form
            _bankNameController.text = tenant.config.bankName ?? '';
            _bankAccountNoController.text = tenant.config.bankAccountNo ?? '';
            _bankAccountNameController.text = tenant.config.bankAccountName ?? '';
            _contributionAmountController.text = 
                tenant.config.contributionAmount.toStringAsFixed(0);
            _dueDayController.text = tenant.config.contributionDueDay.toString();
            
            _selectedFrequency = tenant.config.contributionFrequency;
            _selectedMonth = tenant.config.contributionDueMonth; // Can be null
          });
        }
      }
    }
  }

  Future<void> _saveSettings() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    try {
      final newConfig = _tenant!.config.copyWith(
        bankName: _bankNameController.text.trim(),
        bankAccountNo: _bankAccountNoController.text.trim(),
        bankAccountName: _bankAccountNameController.text.trim(),
        contributionAmount: double.parse(_contributionAmountController.text),
        contributionDueDay: int.parse(_dueDayController.text),
        contributionFrequency: _selectedFrequency,
        contributionDueMonth: _selectedFrequency == 'yearly' ? _selectedMonth : null,
      );

      await _firestoreService.updateTenantConfig(_tenantId!, newConfig);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Pengaturan berhasil disimpan'),
            backgroundColor: AppTheme.successColor,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(title: const Text('Pengaturan Paguyuban')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pengaturan Paguyuban'),
        actions: [
          TextButton(
            onPressed: _isSaving ? null : _saveSettings,
            child: _isSaving
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Text('Simpan', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            // Tenant Code Section
            Container(
              padding: EdgeInsets.all(16.w),
              margin: EdgeInsets.only(bottom: 24.h),
              decoration: BoxDecoration(
                color: Colors.green.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: Colors.green.withValues(alpha: 0.3)),
              ),
              child: Column(
                children: [
                  Text(
                    'Kode Tenant (Untuk Login Warga Baru)',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[700],
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: SelectableText(
                          _tenantId ?? '-',
                          style: TextStyle(
                            fontSize: 20.sp,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                            color: Colors.green[800],
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      IconButton(
                        icon: Icon(Icons.copy, size: 22, color: Colors.green[700]),
                        onPressed: () {
                          if (_tenantId != null) {
                            Clipboard.setData(ClipboardData(text: _tenantId!));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(content: Text('Kode tenant disalin!')),
                            );
                          }
                        },
                        tooltip: 'Salin Kode',
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    'Bagikan kode ini ke warga yang ingin bergabung',
                    style: TextStyle(fontSize: 11.sp, color: Colors.grey),
                  ),
                ],
              ),
            ),
            
            // Bank Info Section
            Text(
              'Informasi Rekening',
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            Text(
              'Digunakan untuk menampilkan tujuan transfer ke member',
              style: TextStyle(fontSize: 13.sp, color: Colors.grey),
            ),
            SizedBox(height: 16.h),

            TextFormField(
              controller: _bankNameController,
              decoration: const InputDecoration(
                labelText: 'Nama Bank',
                hintText: 'Contoh: BCA, Mandiri, BRI',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.account_balance),
              ),
              validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
            ),
            SizedBox(height: 12.h),

            TextFormField(
              controller: _bankAccountNoController,
              decoration: const InputDecoration(
                labelText: 'Nomor Rekening',
                hintText: '1234567890',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.numbers),
              ),
              keyboardType: TextInputType.number,
              validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
            ),
            SizedBox(height: 12.h),

            TextFormField(
              controller: _bankAccountNameController,
              decoration: const InputDecoration(
                labelText: 'Atas Nama',
                hintText: 'Nama pemilik rekening',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.person),
              ),
              validator: (v) => v?.isEmpty ?? true ? 'Wajib diisi' : null,
            ),
            SizedBox(height: 32.h),

            // Contribution Settings
            Text(
              'Pengaturan Iuran',
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
            ),
            SizedBox(height: 16.h),

            TextFormField(
              controller: _contributionAmountController,
              decoration: const InputDecoration(
                labelText: 'Nominal Iuran',
                prefixText: 'Rp ',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.payments),
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                if (v?.isEmpty ?? true) return 'Wajib diisi';
                if (double.tryParse(v!) == null) return 'Masukkan angka valid';
                return null;
              },
            ),
            SizedBox(height: 12.h),

            // Frequency Dropdown
            DropdownButtonFormField<String>(
              value: _selectedFrequency,
              decoration: const InputDecoration(
                labelText: 'Frekuensi Iuran',
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.calendar_today),
              ),
              items: const [
                 DropdownMenuItem(value: 'weekly', child: Text('Mingguan')),
                 DropdownMenuItem(value: 'monthly', child: Text('Bulanan')),
                 DropdownMenuItem(value: 'yearly', child: Text('Tahunan')),
              ],
              onChanged: (v) {
                setState(() {
                  _selectedFrequency = v!;
                  if (v == 'yearly' && _selectedMonth == null) {
                    _selectedMonth = 1; // Default Jan
                  }
                });
              },
            ),
            SizedBox(height: 12.h),

            // Month Dropdown for Yearly
            if (_selectedFrequency == 'yearly') ...[
              DropdownButtonFormField<int>(
                value: _selectedMonth,
                decoration: const InputDecoration(
                  labelText: 'Bulan Jatuh Tempo',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.date_range),
                ),
                items: List.generate(12, (index) {
                  return DropdownMenuItem(
                    value: index + 1,
                    child: Text(_monthNames[index]),
                  );
                }),
                onChanged: (v) => setState(() => _selectedMonth = v),
              ),
              SizedBox(height: 12.h),
            ],

            TextFormField(
              controller: _dueDayController,
              decoration: InputDecoration(
                labelText: 'Tanggal Jatuh Tempo',
                hintText: _selectedFrequency == 'weekly' ? '1-7 (1=Senin)' : '1-28',
                border: const OutlineInputBorder(),
                prefixIcon: const Icon(Icons.event),
                helperText: _getDueDayHelperText(),
              ),
              keyboardType: TextInputType.number,
              validator: (v) {
                if (v?.isEmpty ?? true) return 'Wajib diisi';
                final day = int.tryParse(v!);
                
                if (_selectedFrequency == 'weekly') {
                  if (day == null || day < 1 || day > 7) return 'Masukkan 1-7 (1=Senin)';
                } else {
                  // Monthly & Yearly
                  if (day == null || day < 1 || day > 28) return 'Masukkan tanggal 1-28';
                }
                return null;
              },
            ),
            SizedBox(height: 32.h),

            // Info card
            Card(
              color: Colors.blue.withValues(alpha: 0.1),
              child: Padding(
                padding: EdgeInsets.all(16.w),
                child: Row(
                  children: [
                    Icon(Icons.info, color: Colors.blue),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Text(
                        'Setiap tagihan akan otomatis mendapat kode unik untuk memudahkan pelacakan di mutasi rekening.',
                        style: TextStyle(color: Colors.blue[800], fontSize: 13.sp),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }


  String _getDueDayHelperText() {
    switch (_selectedFrequency) {
      case 'weekly':
        return 'Hari jatuh tempo setiap minggu (1=Senin)';
      case 'yearly':
        return 'Tanggal jatuh tempo pada bulan yang dipilih';
      default:
        return 'Tanggal jatuh tempo setiap bulan';
    }
  }
}
