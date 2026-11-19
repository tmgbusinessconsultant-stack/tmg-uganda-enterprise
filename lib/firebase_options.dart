import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

class DefaultFirebaseOptions {
  static bool get isConfigured =>
      !web.apiKey.startsWith('PASTE_YOUR_');

  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.windows:
        return web;
      default:
        return web;
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyC9o1sWsI4Zw6wJJG-_wEC_gPhA6ZeihxM',
    appId: '1:984488179396:web:891d143d5baa12b9b37991',
    messagingSenderId: '984488179396',
    projectId: 'tmg-uganda-enterprise',
    authDomain: '://firebaseapp.com',
    storageBucket: 'tmg-uganda-enterprise.firebasestorage.app',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyBp7tknRhfHWv-NHmlItGG-ZAzzK0VyCX4',
    appId: '1:904400179396:android:d05afcd158ac3c63b37991',
    messagingSenderId: '984488179396',
    projectId: 'tmg-uganda-enterprise',
    storageBucket: 'tmg-uganda-enterprise.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyC9o1sWsI4Zw6wJJG-_wEC_gPhA6ZeihxM',
    appId: '1:984488179396:web:891d143d5baa12b9b37991',
    messagingSenderId: '984488179396',
    projectId: 'tmg-uganda-enterprise',
    storageBucket: 'tmg-uganda-enterprise.firebasestorage.app',
    iosBundleId: 'com.tmguganda.enterprise',
  );
}

