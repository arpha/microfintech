import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:microfintech/app/app.dart';
import 'package:microfintech/services/tenant_service.dart';
import 'package:microfintech/services/user_service.dart';
import 'package:microfintech/services/accessibility_service.dart';
import 'package:microfintech/services/notification_service.dart';
import 'package:microfintech/services/iap_service.dart';
import 'package:microfintech/services/version_service.dart';
import 'firebase_options.dart';



import 'package:flutter/services.dart';
import 'package:microfintech/app_config.dart';
import 'package:microfintech/presentation/widgets/startup_guard.dart';

void main() async {
  // Default to prod if run directly (though we should use main_dev/main_prod)
  mainCommon(AppConfig(
    appName: 'MicroFintech',
    environment: Environment.prod,
    firebaseOptions: DefaultFirebaseOptions.currentPlatform,
  ));
}



void mainCommon(AppConfig config) async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
  ]);
  
  runApp(
    StartupGuard(
      config: config,
      builder: (context, appConfig) => App(config: appConfig),
    ),
  );
}

// Web splash removal - only needed for web builds
void _removeWebSplash() {
  // No-op on mobile platforms
}
