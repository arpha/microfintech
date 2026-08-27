import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:microfintech/services/emergency_alarm_service.dart';
import 'package:url_launcher/url_launcher.dart';

class EmergencyOverlayPage extends StatefulWidget {
  final Map<String, dynamic> data;

  const EmergencyOverlayPage({super.key, required this.data});

  @override
  State<EmergencyOverlayPage> createState() => _EmergencyOverlayPageState();
}

class _EmergencyOverlayPageState extends State<EmergencyOverlayPage> with SingleTickerProviderStateMixin {
  final _alarmService = EmergencyAlarmService();
  bool _alarmStopped = false;
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _alarmService.startAlarm();

    _pulseController = AnimationController(
       vsync: this,
       duration: const Duration(seconds: 1),
    )..repeat(reverse: true);

    _pulseAnimation = Tween<double>(begin: 1.0, end: 1.15).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _alarmService.stopAlarm();
    _pulseController.dispose();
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

  void _handleButtonPress() {
    if (!_alarmStopped) {
      _alarmService.stopAlarm();
      setState(() {
        _alarmStopped = true;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final senderName = widget.data['senderName'] ?? 'Seseorang';
    
    return Scaffold(
      body: Stack(
        children: [
          // Dynamic Urgent Background
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            decoration: BoxDecoration(
              gradient: RadialGradient(
                colors: [
                  Colors.red.shade600,
                  Colors.red.shade900,
                  const Color(0xFF4A0000),
                ],
                center: Alignment.center,
                radius: 1.2,
              ),
            ),
            child: Stack(
              children: [
                 Positioned(
                  top: -100.h,
                  right: -100.w,
                  child: Container(
                    width: 400.w,
                    height: 400.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.03),
                    ),
                  ),
                ),
                Positioned(
                  bottom: -150.h,
                  left: -50.w,
                  child: Container(
                    width: 300.w,
                    height: 300.w,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white.withOpacity(0.02),
                    ),
                  ),
                ),
              ],
            ),
          ),
          
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 24.h),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Pulsing Warning Icon
                  ScaleTransition(
                    scale: _pulseAnimation,
                    child: Container(
                      padding: EdgeInsets.all(20.w),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white.withOpacity(0.15),
                        border: Border.all(color: Colors.white.withOpacity(0.2), width: 2),
                      ),
                      child: Icon(
                        Icons.report_problem_rounded,
                        size: 80.sp,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  
                  SizedBox(height: 32.h),
                  
                  Text(
                    'PANGGILAN DARURAT',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w900,
                      color: Colors.white.withOpacity(0.8),
                      letterSpacing: 4,
                    ),
                  ),
                  
                  SizedBox(height: 8.h),
                  
                  Text(
                    'SOS!',
                    style: TextStyle(
                      fontSize: 64.sp,
                      fontWeight: FontWeight.w900,
                      color: Colors.white,
                      letterSpacing: -2,
                      shadows: [
                        Shadow(
                          color: Colors.black.withOpacity(0.3),
                          blurRadius: 10,
                          offset: const Offset(0, 5),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 40.h),
                  
                  // Glass Container for User Info
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(28.w),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(32.r),
                      border: Border.all(color: Colors.white.withOpacity(0.2), width: 1.5),
                    ),
                    child: Column(
                      children: [
                        Text(
                          senderName.toUpperCase(),
                          style: TextStyle(
                            fontSize: 24.sp,
                            fontWeight: FontWeight.w900,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                          textAlign: TextAlign.center,
                        ),
                        SizedBox(height: 8.h),
                        Container(
                          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(20.r),
                          ),
                          child: Text(
                            'MEMBUTUHKAN BANTUAN SEGERA',
                            style: TextStyle(
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ),
                        SizedBox(height: 32.h),
                        
                        // Action Button: Map
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: _openMaps,
                            icon: const Icon(Icons.location_on_rounded),
                            label: const Text('LIHAT LOKASI DI PETA'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.white,
                              foregroundColor: Colors.red.shade900,
                              elevation: 0,
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                              textStyle: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  const Spacer(),
                  
                  // Bottom Stop Button
                  SizedBox(
                    width: double.infinity,
                    height: 64.h,
                    child: OutlinedButton.icon(
                      onPressed: _handleButtonPress,
                      icon: Icon(_alarmStopped ? Icons.close_rounded : Icons.notifications_off_rounded),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(color: Colors.white.withOpacity(0.5), width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20.r),
                        ),
                      ),
                      label: Text(
                        _alarmStopped ? 'TUTUP HALAMAN' : 'BERHENTIKAN ALARM',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(height: 24.h),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
