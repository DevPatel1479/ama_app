import 'dart:async';

import 'package:ama_legal_solutions/models/image_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class RealtimeImageProvider extends ChangeNotifier {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool _disposed = false;
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _subscriptionsByType = {};
  final Map<String, bool> _loadingByType = {};
  String _imgType = 'home';
  String get imgType => _imgType;

  List<ImageModel> _images = [];
  bool _isLoading = true;
  String? _error;
  Map<String, List<ImageModel>> imagesByType = {};

  List<ImageModel> get images => imagesByType[_imgType] ?? _images;
  bool get isLoading => _loadingByType[_imgType] ?? _isLoading;
  String? get error => _error;

  bool isLoadingFor(String type) => _loadingByType[type] ?? false;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void listenImages(String type) {
    final normalizedType = type.trim();
    if (normalizedType.isEmpty) return;

    _imgType = normalizedType;

    // Already actively listening to this carousel type — reuse existing stream
    if (_subscriptionsByType.containsKey(normalizedType)) {
      _images = imagesByType[normalizedType] ?? const [];
      _isLoading = _loadingByType[normalizedType] ?? false;
      return;
    }

    if (!(imagesByType[normalizedType]?.isNotEmpty ?? false)) {
      _loadingByType[normalizedType] = true;
      _isLoading = true;
    }

    _subscriptionsByType[normalizedType] = _firestore
        .collection('images')
        .doc(normalizedType)
        .snapshots()
        .listen(
          (snapshot) {
            if (_disposed) return;
            try {
              if (!snapshot.exists) {
                imagesByType[normalizedType] = [];
                if (_imgType == normalizedType) _images = [];
                _loadingByType[normalizedType] = false;
                _isLoading = false;
                _safeNotify();
                return;
              }

              final data = snapshot.data();
              final newImages =
                  ModelParsers.asMapList(
                      data?['urls'],
                    ).map(ImageModel.fromJson).toList()
                    ..sort((a, b) => a.priority.compareTo(b.priority));

              imagesByType[normalizedType] = newImages;
              if (_imgType == normalizedType) _images = newImages;
              _loadingByType[normalizedType] = false;
              _isLoading = false;
              _error = null;
              _safeNotify();
            } catch (e) {
              _error = 'Failed to parse banner images.';
              _loadingByType[normalizedType] = false;
              _isLoading = false;
              _safeNotify();
            }
          },
          onError: (Object e) {
            if (_disposed) return;
            _error = 'Unable to load banner images.';
            _loadingByType[normalizedType] = false;
            _isLoading = false;
            _safeNotify();
          },
        );
  }

  @override
  void dispose() {
    _disposed = true;
    for (final sub in _subscriptionsByType.values) {
      unawaited(sub.cancel());
    }
    _subscriptionsByType.clear();
    super.dispose();
  }
}
