import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:microfintech/app_config.dart';
import 'package:microfintech/services/accessibility_service.dart';
import 'package:microfintech/services/iap_service.dart';
import 'package:microfintech/services/notification_service.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/version_service.dart';

class StartupGuard extends StatefulWidget {
  final AppConfig config;
  final Widget Function(BuildContext, AppConfig) builder;

  const StartupGuard({
    super.key,
    required this.config,
    required this.builder,
  });

  @override
  State<StartupGuard> createState() => _StartupGuardState();
}

class _StartupGuardState extends State<StartupGuard> {
  bool _isInitialized = false;
  String _statusMessage = 'Menyiapkan aplikasi...';

  @override
  void initState() {
    super.initState();
    _initialize();
  }

  Future<void> _initialize() async {
    // We wrap everything in a timeout to ensure the app NEVER stays on white/loading screen forever
    try {
      await _runInitialization().timeout(
        const Duration(seconds: 8),
        onTimeout: () {
          debugPrint('⚠️ [StartupGuard] Initialization timed out after 8s. Proceeding anyway.');
        },
      );
    } catch (e) {
      debugPrint('❌ [StartupGuard] Critical Initialization Error: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    }
  }

  Future<void> _runInitialization() async {
    // 1. Firebase (Mandatory first step for most services)
    setState(() => _statusMessage = 'Menghubungkan ke layanan...');
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp(
          options: widget.config.firebaseOptions,
        );
      }
    } catch (e) {
      debugPrint('⚠️ [StartupGuard] Firebase init warning/already existing: $e');
    }

    // 2. Core Services
    setState(() => _statusMessage = 'Memuat data...');
    final notificationService = NotificationService();
    
    await Future.wait([
      TenantService.instance.initialize(),
      UserService.instance.initialize(),
      VersionService().initialize(),
      AccessibilityService.instance.initialize(),
      IAPService.instance.initialize(),
      initializeDateFormatting('id_ID', null),
      notificationService.initialize().catchError((e) => debugPrint('Notification Init Error: $e')),
    ]);

    // 3. Background messaging (Native only)
    if (!kIsWeb) {
      FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isInitialized) {
      return MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF1A56BE)),
        ),
        home: Scaffold(
          backgroundColor: const Color(0xFF1A56BE), // Guyub Primary Blue
          body: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const CircularProgressIndicator(color: Colors.white),
                const SizedBox(height: 24),
                Text(
                  _statusMessage,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return widget.builder(context, widget.config);
  }
}


