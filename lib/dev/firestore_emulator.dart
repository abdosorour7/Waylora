import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

/// Opt-in switch for testing against the local Firestore emulator:
///
///   firebase emulators:start --only firestore \
///     --config firebase_emulator/firebase.json --project waylora-4a845
///   flutter run --dart-define=USE_FIRESTORE_EMULATOR=true
///
/// Ignored in release builds and when the define is not set.
const bool _useFirestoreEmulator = bool.fromEnvironment(
  'USE_FIRESTORE_EMULATOR',
);

const int _firestoreEmulatorPort = 8080;

void connectToFirestoreEmulatorIfEnabled() {
  if (!kDebugMode || !_useFirestoreEmulator) return;

  // The Android emulator reaches the host machine through 10.0.2.2.
  final host = defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : 'localhost';
  FirebaseFirestore.instance.useFirestoreEmulator(host, _firestoreEmulatorPort);
  debugPrint(
    'Firestore: using local emulator at $host:$_firestoreEmulatorPort',
  );
}
