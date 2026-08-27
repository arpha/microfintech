import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/emergency_alert_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/data/models/important_contact_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';
import 'package:microfintech/presentation/widgets/native_ad_widget.dart';
import 'package:microfintech/services/ad_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';

class EmergencyAlertPage extends StatefulWidget {
  final String? tenantId;

  const EmergencyAlertPage({super.key, this.tenantId});

  @override
  State<EmergencyAlertPage> createState() => _EmergencyAlertPageState();
}

class _EmergencyAlertPageState extends State<EmergencyAlertPage> {
  final _firestoreService = FirestoreService();
  String? _tenantId;
  UserModel? _currentUser;
  RoleService? _roleService;
  bool _isSending = false;

  final dateFormat = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');

  @override
  void initState() {
    super.initState();
    _loadUserInfo();
  }

  Future<void> _loadUserInfo() async {
    debugPrint('DEBUG: EmergencyAlertPage _loadUserInfo called');
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid != null) {
      final tenantId = widget.tenantId ?? TenantService.instance.currentTenantId ?? await _firestoreService.getUserTenantId(uid);
      debugPrint('DEBUG: Target tenantId: $tenantId');
      
      if (tenantId != null) {
        // Fast-path: Check local instances before doing network fetches to make navigation instant
        final bool isCurrentTenant = TenantService.instance.currentTenantId == tenantId;
        final bool isPremium = isCurrentTenant 
          ? TenantService.instance.isPremiumActive 
          : ((await _firestoreService.getTenant(tenantId))?.isPremiumActive ?? false);
        
        debugPrint('DEBUG: Target isPremiumActive: $isPremium');
        
        final user = (isCurrentTenant && UserService.instance.currentUser?.id == uid) 
          ? UserService.instance.currentUser 
          : await _firestoreService.getCurrentUser(tenantId, uid);
          
        debugPrint('DEBUG: User loaded: ${user?.name}');
        
        if (mounted && user != null) {
          setState(() {
            _tenantId = tenantId;
            _currentUser = user;
            _roleService = RoleService(user);
          });
        }
      } else {
        debugPrint('DEBUG: Redirecting to dashboard - No Tenant ID');
        if (mounted) context.go('/dashboard');
      }
    } else {
      debugPrint('DEBUG: No UID found in EmergencyAlertPage');
    }
  }

  void _showProRequiredDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.stars_rounded,
                  color: Colors.amber.shade700,
                  size: 44.sp,
                ),
              ),
              SizedBox(height: 20.h),
              Text(
                'Fitur Premium PRO',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey.shade900,
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                'Fitur Layanan & Tombol Darurat khusus untuk grup dengan status Premium PRO.\n\n'
                'Upgrade sekarang untuk mendapatkan akses fitur darurat dan prioritas bantuan!',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey.shade700,
                  height: 1.4,
                ),
              ),
              SizedBox(height: 28.h),
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () {
                        Navigator.pop(dialogContext);
                        if (mounted) context.go('/dashboard');
                      },
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                      child: Text(
                        'Batal',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    flex: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14.r),
                        gradient: LinearGradient(
                          colors: [Colors.amber.shade700, Colors.orange.shade800],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(dialogContext);
                          if (mounted) context.push('/tenant-settings?action=upgrade');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                        ),
                        child: Text(
                          'UPGRADE SEKARANG',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<bool> _handleLocationPermission() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Aktifkan layanan lokasi untuk melanjutkan')),
        );
      }
      return false;
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Izin lokasi diperlukan')),
          );
        }
        return false;
      }
    }

    if (permission == LocationPermission.deniedForever) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Izin lokasi ditolak permanen. Ubah di pengaturan.')),
        );
      }
      return false;
    }

    return true;
  }

  Future<void> _sendPanicAlert() async {
    if (_tenantId == null || _currentUser == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // High Impact Warning Icon
              Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.report_problem_rounded,
                  color: Colors.red,
                  size: 40.sp,
                ),
              ),
              SizedBox(height: 24.h),
              
              Text(
                'Konfirmasi Darurat',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.red.shade900,
                ),
              ),
              SizedBox(height: 16.h),
              
              Text(
                'Anda akan mengirim peringatan darurat ke semua anggota grup.\n\n'
                'Lokasi Anda saat ini akan dibagikan secara otomatis.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[800],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 32.h),
              
              // Action Buttons
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14.r),
                        ),
                      ),
                      child: Text(
                        'Batal',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    flex: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14.r),
                        gradient: LinearGradient(
                          colors: [Colors.red.shade600, Colors.red.shade900],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () => Navigator.pop(context, true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(14.r),
                          ),
                        ),
                        child: Text(
                          'KIRIM SEKARANG',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed != true) return;

    setState(() => _isSending = true);

    try {
      final hasPermission = await _handleLocationPermission();
      if (!hasPermission) {
        setState(() => _isSending = false);
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(accuracy: LocationAccuracy.high),
      );

      final alert = EmergencyAlertModel(
        id: '',
        senderId: _currentUser!.id,
        senderName: _currentUser!.name,
        senderPhone: _currentUser!.phone ?? '-',
        latitude: position.latitude,
        longitude: position.longitude,
        message: 'Darurat! Butuh bantuan!',
        createdAt: DateTime.now(),
      );

      await _firestoreService.sendEmergencyAlert(_tenantId!, alert);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Peringatan darurat terkirim!'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Gagal mengirim: $e')),
        );
      }
    } finally {
      setState(() => _isSending = false);
    }
  }

  Future<void> _openMaps(double lat, double lng) async {
    final url = Uri.parse('https://www.google.com/maps?q=$lat,$lng');
    if (await canLaunchUrl(url)) {
      await launchUrl(url, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _resolveAlert(EmergencyAlertModel alert) async {
    if (_tenantId == null || _currentUser == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Success/Check Icon
              Container(
                width: 72.w,
                height: 72.w,
                decoration: BoxDecoration(
                  color: Colors.green.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.verified_rounded,
                  color: Colors.green.shade600,
                  size: 36.sp,
                ),
              ),
              SizedBox(height: 20.h),
              
              Text(
                'Tandai Selesai',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[900],
                ),
              ),
              SizedBox(height: 12.h),
              
              Text(
                'Apakah situasi darurat ini sudah tertangani? Peringatan akan ditandai sebagai selesai.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              SizedBox(height: 28.h),
              
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                      child: Text(
                        'Batal',
                        style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.green.shade600,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                      child: const Text('Selesai', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      await _firestoreService.resolveEmergencyAlert(
        _tenantId!,
        alert.id,
        _currentUser!.name,
      );
    }
  }

  Future<void> _openWhatsApp(String phone) async {
    // Bersihkan nomor dari karakter non-digit
    var cleanPhone = phone.replaceAll(RegExp(r'[^0-9]'), '');

    // Konversi 08 ke 628
    if (cleanPhone.startsWith('0')) {
      cleanPhone = '62${cleanPhone.substring(1)}';
    }

    final url = Uri.parse('https://wa.me/$cleanPhone');
    try {
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      } else {
        if (mounted) {
           ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Tidak dapat membuka WhatsApp')),
          );
        }
      }
    } catch (e) {
       if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Error: $e')),
          );
       }
    }
  }

  Future<void> _addContact() async {
    final nameController = TextEditingController();
    final numberController = TextEditingController();
    final descController = TextEditingController();

    await showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: SingleChildScrollView(
          child: Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28.r),
            ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Tambah Kontak Penting',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade900,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                'Hubungkan anggota dengan layanan darurat atau pihak berwenang.',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
              ),
              SizedBox(height: 24.h),
              
              // Input Fields
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: 'Nama Kontak/Layanan',
                  hintText: 'Misal: Polresta Bandung',
                  prefixIcon: const Icon(Icons.person_outline_rounded),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: numberController,
                decoration: InputDecoration(
                  labelText: 'Nomor WhatsApp/Telepon',
                  hintText: 'Misal: 08123456789',
                  prefixIcon: const Icon(Icons.phone_iphone_rounded),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
                keyboardType: TextInputType.phone,
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  labelText: 'Keterangan (Opsional)',
                  hintText: 'Misal: Bantuan Keamanan',
                  prefixIcon: const Icon(Icons.description_outlined),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14.r)),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14.r),
                    borderSide: BorderSide(color: Colors.grey.shade200),
                  ),
                ),
              ),
              SizedBox(height: 32.h),

              // Buttons
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                      ),
                      child: Text('Batal', style: TextStyle(color: Colors.grey[600])),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    flex: 2,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14.r),
                        gradient: LinearGradient(
                          colors: [Colors.blue.shade600, Colors.blue.shade800],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.blue.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () async {
                          if (nameController.text.isNotEmpty && numberController.text.isNotEmpty) {
                             final contact = ImportantContactModel(
                              id: '',
                              name: nameController.text,
                              number: numberController.text,
                              description: descController.text,
                              createdAt: DateTime.now(),
                            );
                            await _firestoreService.createEmergencyContact(_tenantId!, contact);

                            // Show Interstitial Ad (Monetization)
                            await AdService.instance.showInterstitialAd();

                            if (mounted) Navigator.pop(context);
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14.r)),
                        ),
                        child: const Text('SIMPAN KONTAK', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteContact(String contactId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28.r)),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(28.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Trash/Warning Icon
              Container(
                width: 72.w,
                height: 72.w,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.delete_sweep_rounded,
                  color: Colors.red.shade600,
                  size: 36.sp,
                ),
              ),
              SizedBox(height: 20.h),
              
              Text(
                'Hapus Kontak?',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[900],
                ),
              ),
              SizedBox(height: 12.h),
              
              Text(
                'Kontak ini akan dihapus secara permanen dari daftar layanan darurat.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              SizedBox(height: 28.h),
              
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                      child: Text(
                        'Batal',
                        style: TextStyle(color: Colors.grey[600], fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context, true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red.shade600,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
                      ),
                      child: const Text('Hapus', style: TextStyle(fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );

    if (confirmed == true) {
      await _firestoreService.deleteEmergencyContact(_tenantId!, contactId);
      
      // Show Interstitial Ad (Monetization)
      await AdService.instance.showInterstitialAd();
    }
  }

  void _copyToClipboard(String number) {
    Clipboard.setData(ClipboardData(text: number));
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Nomor berhasil disalin'),
        duration: Duration(seconds: 1),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isAdmin = _roleService?.isAdmin ?? false;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/dashboard');
            }
          },
        ),
        title: const Text('Layanan Darurat'),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
        actions: [
          if (_roleService?.isKetua ?? false)
             IconButton(
              icon: const Icon(Icons.add_rounded),
              onPressed: _addContact,
              tooltip: 'Tambah Kontak',
            ),
        ],
      ),
      body: Stack(
        children: [
          // Background Header (Same Style as Dashboard Kas)
          Container(
            height: 280.h,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  Colors.red.shade800,
                  Colors.red.shade600,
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
                  top: -50.h,
                  right: -50.w,
                  child: Container(
                    width: 200.w,
                    height: 200.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
                Positioned(
                  bottom: 30.h,
                  left: -30.w,
                  child: Container(
                    width: 120.w,
                    height: 120.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.05),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          ListView(
            padding: EdgeInsets.fromLTRB(16.w, 110.h, 16.w, 100.h),
            children: [
              // Panic Button Section (White Card - High Contrast)
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.12),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    Text(
                      'TOMBOL PANIC',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade700,
                        letterSpacing: 1.2,
                      ),
                    ),
                    SizedBox(height: 20.h),
                    GestureDetector(
                      onTap: _isSending ? null : _sendPanicAlert,
                      child: Container(
                        width: 140.w,
                        height: 140.w,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: _isSending ? Colors.grey[300] : Colors.red,
                          boxShadow: [
                            BoxShadow(
                              color: Colors.red.withOpacity(_isSending ? 0.1 : 0.3),
                              blurRadius: 25,
                              spreadRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          gradient: _isSending ? null : LinearGradient(
                            colors: [Colors.red.shade600, Colors.red.shade900],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                        ),
                        child: Center(
                          child: _isSending
                              ? const CircularProgressIndicator(color: Colors.white)
                              : Icon(
                                  Icons.warning_rounded,
                                  size: 60.sp,
                                  color: Colors.white,
                                ),
                        ),
                      ),
                    ),
                    SizedBox(height: 16.h),
                    Text(
                      _isSending ? 'Sedang Mengirim Peringatan...' : 'Tekan untuk Bantuan Segera',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),

              // Native Ad Integration
              NativeAdWidget(
                margin: EdgeInsets.symmetric(vertical: 16.h),
                height: 120.h,
              ),

              SizedBox(height: 16.h),

              // Important Contacts Section
              Text(
                'Kontak Penting',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12.h),

              StreamBuilder<List<ImportantContactModel>>(
                stream: _firestoreService.getEmergencyContactsStream(_tenantId!),
                builder: (context, snapshot) {
                  if (!snapshot.hasData) return const SizedBox.shrink();

                  final contacts = snapshot.data!;
                  if (contacts.isEmpty) {
                    return Container(
                      padding: EdgeInsets.all(20.w),
                      decoration: BoxDecoration(
                        color: Colors.grey.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(16.r),
                      ),
                      child: Center(
                        child: Text(
                          'Belum ada kontak darurat ditambahkan.',
                          style: TextStyle(color: Colors.grey, fontSize: 13.sp),
                        ),
                      ),
                    );
                  }

                  return Column(
                    children: contacts.map((contact) {
                      return Container(
                        margin: EdgeInsets.only(bottom: 16.h),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(20.r),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                          border: Border.all(color: Colors.grey.withOpacity(0.1)),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(20.r),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () => _openWhatsApp(contact.number),
                              child: Padding(
                                padding: EdgeInsets.all(16.w),
                                child: Row(
                                  children: [
                                    // Contact Icon with Dynamic Gradient/Color
                                    Container(
                                      width: 52.w,
                                      height: 52.w,
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Colors.blue.shade400,
                                            Colors.blue.shade600,
                                          ],
                                        ),
                                        borderRadius: BorderRadius.circular(14.r),
                                        boxShadow: [
                                          BoxShadow(
                                            color: Colors.blue.withOpacity(0.2),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ],
                                      ),
                                      child: const Icon(
                                        Icons.phone_in_talk_rounded,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(width: 16.w),
                                    
                                    // Contact Details
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            contact.name,
                                            style: TextStyle(
                                              fontSize: 15.sp,
                                              fontWeight: FontWeight.bold,
                                              color: Colors.grey[900],
                                            ),
                                          ),
                                          SizedBox(height: 4.h),
                                          Row(
                                            children: [
                                              Icon(
                                                Icons.chat_bubble_outline_rounded,
                                                size: 14.sp,
                                                color: Colors.green,
                                              ),
                                              SizedBox(width: 4.w),
                                              Text(
                                                contact.number,
                                                style: TextStyle(
                                                  fontSize: 13.sp,
                                                  color: Colors.grey[600],
                                                  fontFamily: 'Courier', // Using fixed-width for number looks techy
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    
                                    // Actions
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        // Copy Button
                                        GestureDetector(
                                          onTap: () => _copyToClipboard(contact.number),
                                          child: Container(
                                            padding: EdgeInsets.all(8.w),
                                            decoration: BoxDecoration(
                                              color: Colors.grey.withOpacity(0.1),
                                              borderRadius: BorderRadius.circular(10.r),
                                            ),
                                            child: Icon(
                                              Icons.content_copy_rounded,
                                              color: Colors.grey.shade600,
                                              size: 18.sp,
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 10.w),
                                        if (_roleService?.isKetua ?? false)
                                          GestureDetector(
                                            onTap: () => _deleteContact(contact.id),
                                            child: Container(
                                              padding: EdgeInsets.all(8.w),
                                              decoration: BoxDecoration(
                                                color: Colors.red.withOpacity(0.1),
                                                borderRadius: BorderRadius.circular(10.r),
                                              ),
                                              child: Icon(
                                                Icons.delete_outline_rounded,
                                                color: Colors.red.shade400,
                                                size: 20.sp,
                                              ),
                                            ),
                                          ),
                                        if (_roleService?.isKetua ?? false) SizedBox(width: 10.w),
                                        Container(
                                          padding: EdgeInsets.all(8.w),
                                          decoration: BoxDecoration(
                                            color: Colors.blue.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(10.r),
                                          ),
                                          child: Icon(
                                            Icons.arrow_forward_ios_rounded,
                                            color: Colors.blue.shade600,
                                            size: 16.sp,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  );
                },
              ),

              SizedBox(height: 32.h),

              // Alert List Section
              Text(
                'Riwayat Peringatan Akhir',
                style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
              ),
              SizedBox(height: 12.h),

              StreamBuilder<List<EmergencyAlertModel>>(
                stream: _firestoreService.getEmergencyAlertsStream(_tenantId!),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final alerts = snapshot.data ?? [];

                  if (alerts.isEmpty) {
                    return Container(
                      padding: EdgeInsets.all(32.w),
                      child: Column(
                        children: [
                          Icon(Icons.verified_user_rounded, size: 48.sp, color: Colors.green.withOpacity(0.3)),
                          SizedBox(height: 12.h),
                          Text(
                            'Situasi Aman & Kondusif',
                            style: TextStyle(color: Colors.grey[500], fontSize: 13.sp),
                          ),
                        ],
                      ),
                    );
                  }

                  return Column(
                    children: [
                      for (int i = 0; i < alerts.length; i++) ...[
                        if (i > 0 && i % 3 == 0)
                          Padding(
                            padding: EdgeInsets.only(bottom: 12.h),
                            child: const NativeAdWidget(),
                          ),
                        _buildAlertCard(alerts[i]),
                      ],
                    ],
                  );
                  /* 
                    children: alerts.map((alert) {
                      final isActive = alert.status == AlertStatus.active;

                      return Card(
                        elevation: isActive ? 4 : 0,
                        margin: EdgeInsets.only(bottom: 12.h),
                        // HIGH CONTRAST FIX: Always use white background for card
                        color: Colors.white,
                        surfaceTintColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16.r),
                          side: BorderSide(
                            color: isActive ? Colors.red.shade700 : Colors.grey.withOpacity(0.2),
                            width: isActive ? 2 : 1, // Thick red border for active alerts
                          ),
                        ),
                        child: Column(
                           children: [
                            if (isActive)
                              Container(
                                width: double.infinity,
                                padding: EdgeInsets.symmetric(vertical: 4.h),
                                decoration: BoxDecoration(
                                  color: Colors.red.shade700,
                                  borderRadius: BorderRadius.vertical(top: Radius.circular(14.r)),
                                ),
                                child: Center(
                                  child: Text(
                                    'DARURAT AKTIF',
                                    style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.bold),
                                  ),
                                ),
                              ),
                            ListTile(
                              contentPadding: EdgeInsets.all(16.w),
                              leading: CircleAvatar(
                                backgroundColor: isActive ? Colors.red : Colors.grey[200],
                                child: Icon(
                                  isActive ? Icons.emergency : Icons.check,
                                  color: Colors.white,
                                ),
                              ),
                              title: Text(
                                alert.senderName,
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isActive ? Colors.red.shade900 : Colors.black87,
                                ),
                              ),
                              subtitle: Text(dateFormat.format(alert.createdAt)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.map, color: Colors.blue),
                                    onPressed: () => _openMaps(alert.latitude, alert.longitude),
                                  ),
                                  if (isActive && (_roleService?.isKetua ?? false))
                                    IconButton(
                                      icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.green),
                                      onPressed: () => _resolveAlert(alert),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                  */
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAlertCard(EmergencyAlertModel alert) {
    final isActive = alert.status == AlertStatus.active;

    return Card(
      elevation: isActive ? 4 : 0,
      margin: EdgeInsets.only(bottom: 12.h),
      // HIGH CONTRAST FIX: Always use white background for card
      color: Colors.white,
      surfaceTintColor: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16.r),
        side: BorderSide(
          color: isActive ? Colors.red.shade700 : Colors.grey.withOpacity(0.2),
          width: isActive ? 2 : 1, // Thick red border for active alerts
        ),
      ),
      child: Column(
        children: [
          if (isActive)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 4.h),
              decoration: BoxDecoration(
                color: Colors.red.shade700,
                borderRadius: BorderRadius.vertical(top: Radius.circular(14.r)),
              ),
              child: Center(
                child: Text(
                  'DARURAT AKTIF',
                  style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ListTile(
            contentPadding: EdgeInsets.all(16.w),
            leading: CircleAvatar(
              backgroundColor: isActive ? Colors.red : Colors.grey[200],
              child: Icon(
                isActive ? Icons.emergency : Icons.check,
                color: Colors.white,
              ),
            ),
            title: Text(
              alert.senderName,
              style: TextStyle(
                fontWeight: FontWeight.bold,
                color: isActive ? Colors.red.shade900 : Colors.black87,
              ),
            ),
            subtitle: Text(dateFormat.format(alert.createdAt)),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.map, color: Colors.blue),
                  onPressed: () => _openMaps(alert.latitude, alert.longitude),
                ),
                if (isActive && (_roleService?.isKetua ?? false))
                  IconButton(
                    icon: const Icon(Icons.check_circle_outline_rounded, color: Colors.green),
                    onPressed: () => _resolveAlert(alert),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
