import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase project `hrms-11a30`, from google-services.json and
/// GoogleService-Info.plist. Set in code so every flavor (prod and
/// `.staging`) starts Firebase without the Gradle plugin.
class EssdeeFirebaseOptions {
  static FirebaseOptions? get currentPlatform => switch (defaultTargetPlatform) {
        _ when kIsWeb => null,
        TargetPlatform.android => android,
        TargetPlatform.iOS => ios,
        _ => null,
      };

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyBjlGuCJa4dCEE96p8JD0xMveWL7qRMt_U',
    appId: '1:483240402922:android:9d7f9407da5a0dfe5c1c93',
    messagingSenderId: '483240402922',
    projectId: 'hrms-11a30',
    storageBucket: 'hrms-11a30.firebasestorage.app',
  );

  static const ios = FirebaseOptions(
    apiKey: 'AIzaSyBJt5Wb5eVwLWFMOHYq8LmPuLS7LexBCAw',
    appId: '1:483240402922:ios:605d55be174384fe5c1c93',
    messagingSenderId: '483240402922',
    projectId: 'hrms-11a30',
    storageBucket: 'hrms-11a30.firebasestorage.app',
    iosBundleId: 'com.essdeegroups.hr',
  );
}
