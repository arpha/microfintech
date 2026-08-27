// Production Firebase Options
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptionsProd {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyDHbJJYjaNuyjYhQ531ZVc8PR_q6MxHQI0', // Need web API key for prod if applicable, using fallback
    appId: '1:131964450543:web:0b6c6f6e696e67', // Placeholder if not in JSON, better to check for web
    messagingSenderId: '131964450543',
    projectId: 'microfintech-prod',
    storageBucket: 'microfintech-prod.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDHbJJYjaNuyjYhQ531ZVc8PR_q6MxHQI0',
    appId: '1:131964450543:android:a8e2fdbd3a97471e1b8d1a',
    messagingSenderId: '131964450543',
    projectId: 'microfintech-prod',
    storageBucket: 'microfintech-prod.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyC0L0K0S0', // Placeholder
    appId: '1:131964450543:ios:0b6c6f6e696e67', // Placeholder
    messagingSenderId: '131964450543',
    projectId: 'microfintech-prod',
    storageBucket: 'microfintech-prod.firebasestorage.app',
    iosBundleId: 'com.paguyuban.microfintech',
  );
}
