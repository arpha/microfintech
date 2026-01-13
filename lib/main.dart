import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:microfintech/app/app.dart';
import 'package:microfintech/services/notification_service.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  
  // Initialize locale data for Indonesian
  await initializeDateFormatting('id_ID', null);
  
  // Setup FCM background handler
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  
  // Initialize notification service
  final notificationService = NotificationService();
  await notificationService.initialize();

  // Initialize AdMob (Don't await to prevent blocking startup, and check support)
  if (!kIsWeb) {
    MobileAds.instance.initialize();
  }
  
  runApp(const App());
}
