import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

class QrProvider extends ChangeNotifier {
  bool _disposed = false;
  String? qrUrl;
  bool isLoading = false;
  String? error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> fetchQr({bool force = false}) async {
    if (isLoading) return;
    if (!force && qrUrl != null && qrUrl!.isNotEmpty) return;

    try {
      isLoading = true;
      error = null;
      _safeNotify();

      final doc = await FirebaseFirestore.instance
          .doc('qr_collection/main_qr')
          .get();

      if (doc.exists) {
        final raw = doc.data()?['qr_url']?.toString().trim();
        if (raw != null && raw.isNotEmpty) {
          qrUrl = raw;
        } else {
          error = 'QR not found';
        }
      } else {
        error = 'QR not found';
      }
    } catch (_) {
      error = 'Failed to load QR';
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
