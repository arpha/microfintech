import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:microfintech/app/routes.dart';
import 'package:microfintech/services/emergency_alarm_service.dart';

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  
  // Initialize notification service
  Future<void> initialize() async {
    // Request permission for iOS
    final settings = await _messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    
    if (kDebugMode) {
      print('Notification permission: ${settings.authorizationStatus}');
    }
    
    // Get FCM token for this device
    final token = await _messaging.getToken();
    if (kDebugMode) {
      print('FCM Token: $token');
    }
    
    // Handle foreground messages
    FirebaseMessaging.onMessage.listen(_handleForegroundMessage);
    
    // Handle background opened messages
    FirebaseMessaging.onMessageOpenedApp.listen(_handleBackgroundMessage);
    
    // Check for initial message (app opened from terminated state via notification)
    final initialMessage = await _messaging.getInitialMessage();
    if (initialMessage != null) {
      _handleBackgroundMessage(initialMessage);
    }
  }
  
  // Get FCM token for server to send targeted notifications
  Future<String?> getToken() async {
    return await _messaging.getToken();
  }
  
  // Subscribe to topic (e.g., tenant-based notifications)
  Future<void> subscribeToTopic(String tenantId) async {
    await _messaging.subscribeToTopic('tenant_$tenantId');
    if (kDebugMode) {
      print('Subscribed to topic: tenant_$tenantId');
    }
  }
  
  // Unsubscribe from topic
  Future<void> unsubscribeFromTopic(String tenantId) async {
    await _messaging.unsubscribeFromTopic('tenant_$tenantId');
    if (kDebugMode) {
      print('Unsubscribed from topic: tenant_$tenantId');
    }
  }
  
  void _handleForegroundMessage(RemoteMessage message) {
    if (kDebugMode) {
      print('Foreground message: ${message.notification?.title}');
      print('Data: ${message.data}');
    }

    // Check for emergency alert
    if (message.data['type'] == 'emergency') {
      _triggerEmergencyAlert(message.data);
      return;
    }
    
    // Show in-app notification or snackbar here
    // You can use a callback to notify the UI
  }
  
  void _handleBackgroundMessage(RemoteMessage message) {
    if (kDebugMode) {
      print('Background message opened: ${message.notification?.title}');
      print('Data: ${message.data}');
    }
    
    // Navigate to specific screen based on notification data
    if (message.data['type'] == 'emergency') {
      _triggerEmergencyAlert(message.data);
    }
  }

  void _triggerEmergencyAlert(Map<String, dynamic> data) {
    // Start Alarm
    EmergencyAlarmService().startAlarm();
    
    // Navigate to Overlay
    // We use push to stack it on top of whatever is there
    appRouter.push('/emergency-overlay', extra: data);
  }
}

// Background message handler
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    print('Handling background message: ${message.messageId}');
  }

  // If coming from Data-Only message (no 'notification' block) which is expected for Emergency
  if (message.data['type'] == 'emergency') {
    // 1. Initialize Local Notifications
    final flutterLocalNotificationsPlugin = FlutterLocalNotificationsPlugin();
    
    // Android Initialization
    const AndroidInitializationSettings initializationSettingsAndroid =
        AndroidInitializationSettings('@mipmap/ic_launcher');
        
    const InitializationSettings initializationSettings = InitializationSettings(
      android: initializationSettingsAndroid,
    );
    
    await flutterLocalNotificationsPlugin.initialize(
      initializationSettings,
      onDidReceiveNotificationResponse: (details) async {
        if (details.actionId == 'stop_alarm') {
          final alarmService = EmergencyAlarmService();
          await alarmService.stopAlarm();
        } else {
           // If tapped on body, assume we want to open overlay (which is default behavior via appRouter/FCM)
           // But here we're in background isolate potentially?
           // No, we rely on fullScreenIntent launching activity.
        }
      },
      onDidReceiveBackgroundNotificationResponse: notificationTapBackground,
    );

    // 2. Play Alarm Sound (Background Service)
    // REMOVED: alarmService.startAlarm() - This runs in a separate isolate and cannot be stopped easily by UI.
    // We rely on 'insistent' notification flag instead.

    // 3. Show Heads-Up Notification with Full Screen Intent
    final AndroidNotificationDetails androidPlatformChannelSpecifics =
        AndroidNotificationDetails(
      'emergency_channel_high',
      'Emergency Alerts',
      channelDescription: 'Used for critical emergency alerts',
      importance: Importance.max,
      priority: Priority.max,
      ticker: 'ticker',
      fullScreenIntent: true,
      category: AndroidNotificationCategory.call,
      visibility: NotificationVisibility.public,
      // Use default sound or custom raw resource 'alarm'
      // sound: RawResourceAndroidNotificationSound('alarm'), 
      playSound: true,
      enableVibration: true,
      
      // CRITICAL: Insistent flag makes the notification sound loop continuously 
      // until the notification is cancelled/dismissed.
      // FLAG_INSISTENT = 4
      additionalFlags: Int32List.fromList(<int>[4]), 
      
      actions: [
        AndroidNotificationAction(
          'stop_alarm',
          'MATIKAN ALARM',
          showsUserInterface: true,
          cancelNotification: true,
        ),
      ],
    );
    
    final NotificationDetails platformChannelSpecifics =
        NotificationDetails(android: androidPlatformChannelSpecifics);

    await flutterLocalNotificationsPlugin.show(
      0,
      message.data['title'] ?? 'DARURAT!',
      message.data['body'] ?? 'Membutuhkan bantuan segera!',
      platformChannelSpecifics,
      payload: 'emergency',
    );
  }
}

@pragma('vm:entry-point')
void notificationTapBackground(NotificationResponse notificationResponse) {
  // handle action
  if (notificationResponse.actionId == 'stop_alarm') {
     EmergencyAlarmService().stopAlarm();
  }
}
