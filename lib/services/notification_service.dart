import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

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
      print('Body: ${message.notification?.body}');
      print('Data: ${message.data}');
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
    // e.g., if (message.data['type'] == 'contribution_reminder') navigate to contributions
  }
}

// Background message handler (must be top-level function)
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  if (kDebugMode) {
    print('Handling background message: ${message.messageId}');
  }
}
