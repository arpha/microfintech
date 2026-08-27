import 'dart:async';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'dart:typed_data';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:microfintech/app/routes.dart';
import 'package:microfintech/services/emergency_alarm_service.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:microfintech/services/firestore_service.dart';

class NotificationService {
  final FirebaseMessaging _messaging = FirebaseMessaging.instance;
  
  // Debounce for emergency alerts to prevent duplicate pages
  String? _lastEmergencyAlertId;
  DateTime? _lastEmergencyAlertTime;
  
  // Initialize notification service
  Future<void> initialize() async {
    try {
      // Request permission
      // On Web, this triggers the browser permission dialog.
      try {
        await _messaging.requestPermission(
          alert: true,
          badge: true,
          sound: true,
        ).timeout(const Duration(seconds: 5));
      } catch (e) {
        debugPrint('NotificationService: Permission request error/timeout: $e');
      }
      
      // Get FCM token for this device
      // CRITICAL: Web often requires a vapidKey. If getToken hangs, the app hangs.
      final token = await _messaging.getToken(
        // vapidKey: "YOUR_VAPID_KEY_HERE",
      ).timeout(const Duration(seconds: 5), onTimeout: () {
        debugPrint('NotificationService: GetToken timed out');
        return null;
      });

      if (kDebugMode) {
        print('FCM Token: $token');
      }

      // Save token to firestore if user is logged in
      if (token != null) {
        final uid = FirebaseAuth.instance.currentUser?.uid;
        if (uid != null) {
          // Fire and forget to not block startup
          FirestoreService().saveDeviceTokenToAllTenants(uid, token).catchError((e) {
            debugPrint('NotificationService: Failed to save token: $e');
          });
        }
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
    } catch (e) {
      debugPrint('NotificationService: Error during initialization: $e');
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
    
    // Show in-app notification (snackbar)
    // We can use a global key or just print for now if no UI callback setup
    print("New Notification: ${message.notification?.title}");
  }
  
  void _handleBackgroundMessage(RemoteMessage message) {
    if (kDebugMode) {
      print('Background message opened: ${message.notification?.title}');
      print('Data: ${message.data}');
    }
    
    final type = message.data['type'];
    final tenantId = message.data['tenantId'];

    // 1. Emergency
    if (type == 'emergency') {
      _triggerEmergencyAlert(message.data);
      return;
    }

    // 2. Tenant Switching (if needed)
    if (tenantId != null) {
      // We might need to switch tenant first usually, 
      // but let the page handle it or user can do it manually.
      // Ideally, we force switch if possible, currently we just assume context.
    }

    // 3. Navigation Logic
    if (type == 'payment_validation') {
      appRouter.push('/pending-payments');
    } else if (type == 'member_validation') {
       appRouter.push('/pending-users');
    } else if (type == 'contribution_detail' || type == 'contribution_list') {
       appRouter.push('/contributions');
    } else if (type == 'profile') {
       appRouter.go('/profile'); 
    } else if (type == 'admin_collections') {
       appRouter.push('/waste-bank/admin-collections');
    } else if (type == 'waste_collection_history') {
       appRouter.push('/waste-bank/request-collection');
    } else if (type == 'poll') {
       final pollId = message.data['pollId'];
       if (pollId != null && pollId.toString().isNotEmpty) {
         appRouter.push('/polls/$pollId');
       } else {
         appRouter.push('/polls');
       }
    }
  }

  void _triggerEmergencyAlert(Map<String, dynamic> data) {
    final alertId = data['alertId'] as String?;
    final now = DateTime.now();
    
    // Debounce: Skip if same alertId within 5 seconds
    if (alertId != null && alertId == _lastEmergencyAlertId) {
      if (_lastEmergencyAlertTime != null && 
          now.difference(_lastEmergencyAlertTime!).inSeconds < 5) {
        if (kDebugMode) {
          print('Skipping duplicate emergency alert: $alertId');
        }
        return;
      }
    }
    
    // Update tracking
    _lastEmergencyAlertId = alertId;
    _lastEmergencyAlertTime = now;
    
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
        AndroidInitializationSettings('ic_notification');
        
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
      fullScreenIntent: false,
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
