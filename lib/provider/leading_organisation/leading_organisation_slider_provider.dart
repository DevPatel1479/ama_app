import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class LeadingOrganisationSliderProvider extends ChangeNotifier {
  bool _disposed = false;
  final List<String> _images = [];
  List<String> get images => _images;

  bool _loading = true;
  bool get loading => _loading;

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void init() {
    unawaited(_sub?.cancel());

    _sub = FirebaseFirestore.instance
        .collection('leading_organisation')
        .where('active', isEqualTo: true)
        .orderBy('order')
        .snapshots()
        .listen(
          (snapshot) {
            if (_disposed) return;
            final newImages = <String>[];
            for (final doc in snapshot.docs) {
              final url = doc.data()['url']?.toString().trim();
              if (url != null && url.isNotEmpty) {
                newImages.add(url);
              }
            }

            final bool wasLoading = _loading;
            _loading = false;

            if (listEquals(_images, newImages)) {
              if (wasLoading) _safeNotify();
              return;
            }

            _images
              ..clear()
              ..addAll(newImages);
            _safeNotify();
          },
          onError: (Object error) {
            if (_disposed) return;
            if (kDebugMode) {
              debugPrint('LeadingOrganisationSliderProvider error: $error');
            }
            _loading = false;
            _safeNotify();
          },
        );
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_sub?.cancel());
    super.dispose();
  }
}
