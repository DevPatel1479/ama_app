import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/query_remarks_model.dart';
import 'package:flutter/foundation.dart';

class QueryRemarksProvider with ChangeNotifier {
  final ApiService apiService;

  QueryRemarksProvider({required this.apiService});

  bool _disposed = false;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _successMessage;
  String? get successMessage => _successMessage;

  QueryRemarksResponse? _response;
  QueryRemarksResponse? get response => _response;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<bool> updateRemarks({
    required String queryId,
    String? parentDocId,
    required String remarks,
    String? operatorRole,
  }) async {
    if (_isLoading) return false;
    _isLoading = true;
    _errorMessage = null;
    _successMessage = null;
    _safeNotify();

    try {
      final body = {
        'queryId': queryId,
        'parentDocId': parentDocId,
        'remarks': remarks,
        'operatorRole': operatorRole,
      };

      final res = await apiService.patch(Endpoints.updateQueryRemarks, body);
      final jsonData = ApiService.tryDecodeJsonMap(res.body);

      if (ApiService.isSuccessStatus(res.statusCode) &&
          jsonData?['success'] == true) {
        _response = QueryRemarksResponse.fromJson(jsonData!);
        _successMessage = (jsonData['message'] ?? 'Remarks updated').toString();
        return true;
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          res,
          fallback: 'Failed to update remarks',
        );
        return false;
      }
    } catch (e) {
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to update remarks.',
      );
      return false;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  void resetState() {
    _isLoading = false;
    _errorMessage = null;
    _successMessage = null;
    _response = null;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
