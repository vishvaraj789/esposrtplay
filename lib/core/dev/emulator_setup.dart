
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';

const bool _useEmulatorFlag =
bool.fromEnvironment('USE_EMULATOR');

const String _host = String.fromEnvironment(
  'EMU_HOST',
  defaultValue: 'localhost',
);

bool get usingEmulators => kDebugMode && _useEmulatorFlag;

Future<void> connectToEmulatorsIfRequested() async {
  if (!usingEmulators) return;

  // Firestore Emulator
  FirebaseFirestore.instance.useFirestoreEmulator(
    _host,
    8085,
  );

  // Authentication Emulator
  await FirebaseAuth.instance.useAuthEmulator(
    _host,
    9099,
  );

  // Cloud Functions Emulator
  FirebaseFunctions.instanceFor(
    region: 'asia-south1',
  ).useFunctionsEmulator(
    _host,
    5001,
  );

  debugPrint(
    '[demo] Firebase Emulators connected: $_host',
  );
}
