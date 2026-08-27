// Development Firebase Options
// ignore_for_file: type=lint
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptionsDev {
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
    apiKey: 'AIzaSyCZhKweRMUGzitIFGIFOcWJaefoKLq1B8Q',
    appId: '1:134888744880:web:073d4b7871d2781e699875',
    messagingSenderId: '134888744880',
    projectId: 'microfintech-paguyuban',
    authDomain: 'microfintech-paguyuban.firebaseapp.com',
    storageBucket: 'microfintech-paguyuban.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCZhKweRMUGzitIFGIFOcWJaefoKLq1B8Q',
    appId: '1:134888744880:android:32fbcf758fb572a6699875',
    messagingSenderId: '134888744880',
    projectId: 'microfintech-paguyuban',
    storageBucket: 'microfintech-paguyuban.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAbhjvL7QPUR7CVBZxuVZ1hqEJTQ2FDtco',
    appId: '1:134888744880:ios:2f71defa5e2a610e699875',
    messagingSenderId: '134888744880',
    projectId: 'microfintech-paguyuban',
    storageBucket: 'microfintech-paguyuban.firebasestorage.app',
    iosBundleId: 'com.paguyuban.microfintech.dev',
  );
}
