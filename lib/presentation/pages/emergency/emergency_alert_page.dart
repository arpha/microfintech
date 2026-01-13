import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:intl/intl.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/data/models/emergency_alert_model.dart';
import 'package:microfintech/data/models/user_model.dart';
import 'package:microfintech/services/firestore_service.dart';
import 'package:microfintech/services/role_service.dart';

class EmergencyAlertPage extends StatefulWidget {
  const EmergencyAlertPage({super.key});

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
      builder: (context) => AlertDialog(
        title: const Text('Konfirmasi Darurat'),
        content: const Text(
          'Anda akan mengirim peringatan darurat ke semua warga.\n\n'
          'Lokasi Anda akan dibagikan.\n\n'
          'Lanjutkan?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('KIRIM DARURAT', style: TextStyle(color: Colors.white)),
          ),
        ],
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
      builder: (context) => AlertDialog(
        title: const Text('Tandai Selesai'),
        content: const Text('Tandai peringatan ini sudah tertangani?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Batal'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Selesai'),
          ),
        ],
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

  @override
  Widget build(BuildContext context) {
    if (_tenantId == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final isAdmin = _roleService?.isAdmin ?? false;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Darurat'),
        backgroundColor: Colors.red,
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Panic Button Section
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(24.w),
            color: Colors.red.shade50,
            child: Column(
              children: [
                Text(
                  'TOMBOL DARURAT',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.red,
                  ),
                ),
                SizedBox(height: 16.h),
                GestureDetector(
                  onTap: _isSending ? null : _sendPanicAlert,
                  child: Container(
                    width: 120.w,
                    height: 120.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _isSending ? Colors.grey : Colors.red,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.red.withValues(alpha: 0.4),
                          blurRadius: 20,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Center(
                      child: _isSending
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Icon(
                              Icons.warning_rounded,
                              size: 50.sp,
                              color: Colors.white,
                            ),
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  _isSending ? 'Mengirim...' : 'Tekan untuk mengirim peringatan',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.red.shade700,
                  ),
                ),
              ],
            ),
          ),

          // Alert List
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                Text(
                  'Riwayat Peringatan',
                  style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.bold),
                ),
              ],
            ),
          ),

          Expanded(
            child: StreamBuilder<List<EmergencyAlertModel>>(
              stream: _firestoreService.getEmergencyAlertsStream(_tenantId!),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final alerts = snapshot.data ?? [];

                if (alerts.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.check_circle, size: 60.sp, color: Colors.green),
                        SizedBox(height: 8.h),
                        Text(
                          'Tidak ada peringatan darurat',
                          style: TextStyle(color: Colors.grey, fontSize: 14.sp),
                        ),
                      ],
                    ),
                  );
                }

                return ListView.builder(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  itemCount: alerts.length,
                  itemBuilder: (context, index) {
                    final alert = alerts[index];
                    final isActive = alert.status == AlertStatus.active;

                    return Card(
                      color: isActive ? Colors.red.shade50 : null,
                      margin: EdgeInsets.only(bottom: 12.h),
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: isActive ? Colors.red : Colors.grey,
                          child: Icon(
                            isActive ? Icons.warning : Icons.check,
                            color: Colors.white,
                          ),
                        ),
                        title: Text(
                          alert.senderName,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isActive ? Colors.red : null,
                          ),
                        ),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dateFormat.format(alert.createdAt),
                              style: TextStyle(fontSize: 12.sp),
                            ),
                            if (!isActive && alert.resolvedBy != null)
                              Text(
                                'Ditangani oleh ${alert.resolvedBy}',
                                style: TextStyle(fontSize: 11.sp, color: Colors.green),
                              ),
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.location_on, color: Colors.blue),
                              onPressed: () => _openMaps(alert.latitude, alert.longitude),
                              tooltip: 'Lihat Lokasi',
                            ),
                            if (isAdmin && isActive)
                              IconButton(
                                icon: const Icon(Icons.check_circle, color: Colors.green),
                                onPressed: () => _resolveAlert(alert),
                                tooltip: 'Tandai Selesai',
                              ),
                          ],
                        ),
                        isThreeLine: true,
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
