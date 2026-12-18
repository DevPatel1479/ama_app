import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/remark_response_model.dart';
import 'package:flutter/foundation.dart';

class RemarksProvider extends ChangeNotifier {
  final ApiService _apiService;

  RemarksProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _loading = false;
  bool get loading => _loading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  List<RemarkItem> _remarks = [];
  List<RemarkItem> get remarks => _remarks;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> fetchRemarks(String baseUrl, String phone) async {
    if (_loading) return;
    final trimmedPhone = phone.trim();
    if (trimmedPhone.isEmpty) {
      _remarks = [];
      _errorMessage = 'Phone number not available.';
      _safeNotify();
      return;
    }

    _loading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final url = Endpoints.clientRemarks(trimmedPhone);
      final res = await _apiService.get(url);

      if (ApiService.isSuccessStatus(res.statusCode)) {
        final jsonData = ApiService.tryDecodeJsonMap(res.body);
        if (jsonData != null) {
          final remarkResponse = RemarkResponse.fromJson(jsonData);
          if (remarkResponse.success) {
            _remarks = remarkResponse.data;
          } else {
            _remarks = [];
            _errorMessage = remarkResponse.message.isNotEmpty
                ? remarkResponse.message
                : 'No case status updates found.';
          }
        } else {
          _remarks = [];
          _errorMessage = 'Unexpected response from server.';
        }
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          res,
          fallback: 'Failed to load case updates. Please try again later.',
        );
        _remarks = [];
      }
    } catch (e) {
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load case updates.',
      );
      _remarks = [];
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  void clear() {
    _remarks = [];
    _errorMessage = null;
    _loading = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
