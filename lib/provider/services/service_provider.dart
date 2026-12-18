import 'dart:async';

import 'package:ama_legal_solutions/models/services_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class ServicesProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _subscription;
  bool _disposed = false;

  List<ServiceModel> _services = [];
  bool _loading = true;
  String? _errorMessage;

  List<ServiceModel> get services => _services;
  bool get loading => _loading;
  String? get errorMessage => _errorMessage;

  ServicesProvider() {
    _listenServices();
  }

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void retry() {
    _loading = true;
    _errorMessage = null;
    _safeNotify();
    _listenServices();
  }

  void _listenServices() {
    unawaited(_subscription?.cancel());
    _subscription = _db
        .collection('services')
        .where('isActive', isEqualTo: true)
        .orderBy('order')
        .snapshots()
        .listen(
          (snapshot) {
            if (_disposed) return;
            _services = snapshot.docs.map(ServiceModel.fromDoc).toList();
            _errorMessage = null;
            _loading = false;
            _safeNotify();
          },
          onError: (Object error) {
            if (_disposed) return;
            if (kDebugMode) {
              debugPrint('ServicesProvider listener error: $error');
            }
            _errorMessage = 'Unable to load services. Please try again.';
            _loading = false;
            _safeNotify();
          },
        );
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    _subscription = null;
    super.dispose();
  }
}
