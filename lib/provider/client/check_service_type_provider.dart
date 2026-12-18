// providers/check_service_type_provider.dart
import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/check_service_type_response_model.dart';
import 'package:flutter/material.dart';

class CheckServiceTypeProvider extends ChangeNotifier {
  final ApiService _apiService;

  CheckServiceTypeProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isLoading = false;
  CheckServiceTypeResponseModel? _response;
  String? _errorMessage;

  bool get isLoading => _isLoading;
  CheckServiceTypeResponseModel? get response => _response;
  bool get isLoanSettlement => _response?.isLoanSettlement ?? false;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<bool> checkServiceType(
    BuildContext context,
    String phone, {
    bool silent = false,
  }) async {
    if (_isLoading) return _response?.success ?? false;
    final trimmedPhone = phone.trim();
    if (trimmedPhone.isEmpty) {
      _response = null;
      _safeNotify();
      return false;
    }

    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final apiResponse = await _apiService.get(
        Endpoints.checkServiceType(trimmedPhone),
      );

      final jsonData = ApiService.tryDecodeJsonMap(apiResponse.body);
      if (ApiService.isSuccessStatus(apiResponse.statusCode) &&
          jsonData != null) {
        _response = CheckServiceTypeResponseModel.fromJson(jsonData);
        if (!_response!.success) {
          _errorMessage = _response!.message;
          if (!silent && context.mounted) {
            _showError(context, _response!.message);
          }
          return false;
        }
        return true;
      } else {
        _response = null;
        final msg = ApiService.extractErrorMessage(
          apiResponse,
          fallback: 'Unable to check service type.',
        );
        _errorMessage = msg;
        if (!silent && context.mounted) {
          _showError(context, msg);
        }
        return false;
      }
    } catch (e) {
      _response = null;
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Unable to check service type.',
      );
      _errorMessage = msg;
      if (!silent && context.mounted) {
        _showError(context, msg);
      }
      return false;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  void clear() {
    _response = null;
    _errorMessage = null;
    _isLoading = false;
    _safeNotify();
  }

  void _showError(BuildContext context, String message) {
    showCustomMessage(
      context,
      message,
      true,
      duration: const Duration(seconds: 3),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
