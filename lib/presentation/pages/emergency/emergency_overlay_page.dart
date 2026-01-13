import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/app/theme.dart';
import 'package:microfintech/services/emergency_alarm_service.dart';
import 'package:url_launcher/url_launcher.dart';

class EmergencyOverlayPage extends StatefulWidget {
  final Map<String, dynamic> data;

  const EmergencyOverlayPage({super.key, required this.data});

  @override
  State<EmergencyOverlayPage> createState() => _EmergencyOverlayPageState();
}

class _EmergencyOverlayPageState extends State<EmergencyOverlayPage> {
  final _alarmService = EmergencyAlarmService();

  @override
  void initState() {
    super.initState();
    // Start alarm when this page opens
    _alarmService.startAlarm();
  }

  @override
  void dispose() {
    // Ensure alarm stops when page is closed
    _alarmService.stopAlarm();
    super.dispose();
  }

  Future<void> _openMaps() async {
    final lat = double.tryParse(widget.data['latitude'].toString());
    final lng = double.tryParse(widget.data['longitude'].toString());
    
    if (lat != null && lng != null) {
      final url = Uri.parse('https://www.google.com/maps?q=$lat,$lng');
      if (await canLaunchUrl(url)) {
        await launchUrl(url, mode: LaunchMode.externalApplication);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final senderName = widget.data['senderName'] ?? 'Seseorang';
    
    return Scaffold(
      backgroundColor: Colors.red[700],
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.warning_amber_rounded,
                size: 100,
                color: Colors.white,
              ),
              SizedBox(height: 24.h),
              Text(
                'DARURAT!',
                style: TextStyle(
                  fontSize: 40.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
              SizedBox(height: 16.h),
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                ),
                child: Column(
                  children: [
                    Text(
                      senderName,
                      style: TextStyle(
                        fontSize: 24.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.red[800],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    Text(
                      'Membutuhkan Bantuan!',
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: Colors.black87,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 16.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ElevatedButton.icon(
                          onPressed: _openMaps,
                          icon: const Icon(Icons.location_on),
                          label: const Text('LIHAT LOKASI'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const Spacer(),
              SizedBox(
                width: double.infinity,
                height: 60.h,
                child: ElevatedButton(
                  onPressed: () {
                    _alarmService.stopAlarm();
                    Navigator.of(context).pop();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.red[800],
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30.r),
                    ),
                  ),
                  child: Text(
                    'MATIKAN ALARM',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }
}
