// firebase/ama_crm_firebase.dart
import 'package:ama_legal_solutions/firebase/firebase_options_ama_crm.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

class AmaCrmFirebase {
  static const _appName = 'amaCrm';
  static FirebaseApp? _app;
  static FirebaseFirestore? _firestore;
  static Future<FirebaseFirestore>? _initializingFuture;

  static Future<FirebaseFirestore> getFirestore() {
    if (_firestore != null) return Future<FirebaseFirestore>.value(_firestore!);
    if (_initializingFuture != null) return _initializingFuture!;

    _initializingFuture = _initInternal();
    return _initializingFuture!;
  }

  static Future<FirebaseFirestore> _initInternal() async {
    try {
      try {
        _app = Firebase.app(_appName);
      } catch (_) {
        _app = await Firebase.initializeApp(
          name: _appName,
          options: AmaCRMFirebaseOptions.currentPlatform,
        );
      }
      _firestore = FirebaseFirestore.instanceFor(app: _app!);
      return _firestore!;
    } catch (_) {
      _initializingFuture = null;
      rethrow;
    }
  }

  static bool get isInitialized => _firestore != null;
}
