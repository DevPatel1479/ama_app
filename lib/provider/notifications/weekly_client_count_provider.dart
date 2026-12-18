import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/weekly_client_count_model.dart';
import 'package:flutter/foundation.dart';

class WeeklyClientCountProvider extends ChangeNotifier {
  final ApiService _apiService;

  WeeklyClientCountProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _loading = false;
  bool get loading => _loading;

  WeeklyClientCountModel? _weeklyClientCount;
  WeeklyClientCountModel? get weeklyClientCount => _weeklyClientCount;

  String? _error;
  String? get error => _error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> fetchWeeklyClientCount() async {
    if (_loading) return;
    _loading = true;
    _error = null;
    _safeNotify();

    try {
      final response = await _apiService.post(
        Endpoints.getWeeklyClientsCount,
        {},
      );

      if (ApiService.isSuccessStatus(response.statusCode)) {
        final decoded = ApiService.tryDecodeJsonMap(response.body) ?? const {};
        _weeklyClientCount = WeeklyClientCountModel.fromJson(decoded);
      } else {
        _error = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to load weekly client counts.',
        );
      }
    } catch (e) {
      _error = ApiService.friendlyError(
        e,
        fallback: 'Failed to load weekly client counts.',
      );
    } finally {
      _loading = false;
      _safeNotify();
    }
  }

  void clear() {
    _weeklyClientCount = null;
    _error = null;
    _loading = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
