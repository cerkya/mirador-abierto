import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const _needsPlayDeclaration =
    'Background location and location foreground services need a Play '
    'Console declaration with a demo video before the build is uploaded '
    '(Google Play policy on location permissions).';

String? _skipWithoutFirebaseConfig(String path) => File(path).existsSync()
    ? null
    : '$path is not in this checkout: Firebase is optional, see the README';

void main() {
  final manifest = File(
    'android/app/src/main/AndroidManifest.xml',
  ).readAsStringSync();
  final plist = File('ios/Runner/Info.plist').readAsStringSync();

  test(
    'Android declares fine and coarse location and nothing in the background',
    () {
      expect(manifest, contains('android.permission.ACCESS_FINE_LOCATION'));
      expect(manifest, contains('android.permission.ACCESS_COARSE_LOCATION'));
      expect(
        manifest,
        isNot(contains('ACCESS_BACKGROUND_LOCATION')),
        reason: _needsPlayDeclaration,
      );
      expect(
        manifest,
        isNot(contains('FOREGROUND_SERVICE')),
        reason: _needsPlayDeclaration,
      );
      expect(manifest, contains('android.permission.INTERNET'));
    },
  );

  test('the native PostHog and Crashlytics SDKs never start on their own', () {
    expect(
      manifest,
      matches(
        RegExp(r'com\.posthog\.posthog\.AUTO_INIT"\s*android:value="false"'),
      ),
    );
    expect(
      manifest,
      matches(
        RegExp(
          r'firebase_crashlytics_collection_enabled"\s*android:value="false"',
        ),
      ),
    );
    expect(
      plist,
      matches(
        RegExp(r'<key>com\.posthog\.posthog\.AUTO_INIT</key>\s*<false/>'),
      ),
    );
    expect(
      plist,
      matches(
        RegExp(r'<key>FirebaseCrashlyticsCollectionEnabled</key>\s*<false/>'),
      ),
    );
  });

  test(
    'release builds keep the Firebase and PostHog classes R8 would strip',
    () {
      final gradle = File('android/app/build.gradle.kts').readAsStringSync();
      final rules = File('android/app/proguard-rules.pro').readAsStringSync();
      expect(gradle, contains('"proguard-rules.pro"'));
      expect(rules, contains('-keep class com.google.firebase.** { *; }'));
      expect(rules, contains('-keep class com.posthog.** { *; }'));
    },
  );

  test('Android reads the Mirador Firebase project', () {
    final config = File('android/app/google-services.json').readAsStringSync();
    expect(config, contains('"project_id": "mirador-5c64d"'));
    expect(config, contains('"package_name": "com.cerkya.mirador"'));
  }, skip: _skipWithoutFirebaseConfig('android/app/google-services.json'));

  test('iOS explains the location ask in Spanish and keeps background off', () {
    expect(plist, contains('<key>NSLocationWhenInUseUsageDescription</key>'));
    expect(
      plist,
      contains('<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>'),
    );
    expect(plist, contains('Mirador usa tu ubicación'));
    expect(plist, contains('no la guardamos'));
    expect(plist, contains('solo enviamos el código del paradero'));
    expect(plist, contains('al abrir la app'));
    expect(plist, isNot(contains('Permitir ubicación')));
    expect(plist, isNot(contains('UIBackgroundModes')));
  });

  test('the home screen prices widget stays private to the app', () {
    expect(
      manifest,
      matches(
        RegExp(
          r'<receiver\s+android:name="\.PreciosWidget"\s+android:exported="false"',
        ),
      ),
    );
    expect(manifest, contains('@xml/precios_widget_info'));
  });

  test('Android opens shared result pages in Mirador and nothing else', () {
    expect(manifest, contains('android:autoVerify="true"'));
    expect(manifest, contains('android:host="api-mirador.cerkya.com"'));
    for (final prefix in ['obra', 'empresa', 'precios', 'plata']) {
      expect(manifest, contains('android:pathPrefix="/ver/$prefix/"'));
    }
    expect(manifest, isNot(contains('android:pathPrefix="/v1')));
    expect(
      manifest,
      matches(RegExp(r'android:scheme="mirador"\s+android:host="abrir"')),
    );
    expect(
      manifest,
      matches(RegExp(r'flutter_deeplinking_enabled"\s*android:value="true"')),
    );
  });

  test('iOS opens the mirador:// links', () {
    expect(
      plist,
      matches(
        RegExp(
          r'<key>CFBundleURLSchemes</key>\s*<array>\s*<string>mirador</string>',
        ),
      ),
    );
    expect(
      plist,
      matches(RegExp(r'<key>FlutterDeepLinkingEnabled</key>\s*<true/>')),
    );
  });

  test('Android backups leave out the scheduled reminders store', () {
    final rules = File(
      'android/app/src/main/res/xml/backup_rules.xml',
    ).readAsStringSync();
    final extraction = File(
      'android/app/src/main/res/xml/data_extraction_rules.xml',
    ).readAsStringSync();
    const exclude =
        '<exclude domain="sharedpref" path="scheduled_notifications.xml" />';
    expect(rules, contains(exclude));
    for (final section in ['cloud-backup', 'device-transfer']) {
      final body = RegExp(
        '<$section>(.*?)</$section>',
        dotAll: true,
      ).firstMatch(extraction)!.group(1)!;
      expect(body, contains(exclude), reason: section);
    }
  });

  test('iOS ships the Mirador Firebase config inside the Runner bundle', () {
    final config = File(
      'ios/Runner/GoogleService-Info.plist',
    ).readAsStringSync();
    final project = File(
      'ios/Runner.xcodeproj/project.pbxproj',
    ).readAsStringSync();
    expect(
      config,
      matches(
        RegExp(r'<key>BUNDLE_ID</key>\s*<string>com\.cerkya\.mirador</string>'),
      ),
    );
    expect(
      config,
      matches(
        RegExp(r'<key>PROJECT_ID</key>\s*<string>mirador-5c64d</string>'),
      ),
    );
    expect(project, contains('GoogleService-Info.plist in Resources */,'));
  }, skip: _skipWithoutFirebaseConfig('ios/Runner/GoogleService-Info.plist'));
}
