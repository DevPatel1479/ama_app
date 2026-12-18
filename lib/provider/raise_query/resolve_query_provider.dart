import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/resolve_query_model.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class ResolveQueryProvider with ChangeNotifier {
  final ApiService _apiService;

  ResolveQueryProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isLoading = false;
  bool get isLoading => _isLoading;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  void _setLoading(bool value) {
    _isLoading = value;
    _safeNotify();
  }

  Future<bool> resolveQuery({
    required BuildContext context,
    required String operatorRole,
    required String operatorName,
    String? operatorPhone,
    required String queryId,
    String? parentDocId,
    String? remarks,
  }) async {
    if (_isLoading) return false;
    _setLoading(true);

    QueryProvider? queryProvider;
    try {
      queryProvider = Provider.of<QueryProvider>(context, listen: false);
    } catch (_) {}

    try {
      final response = await _apiService.post(Endpoints.markResolvedQuery, {
        'operatorRole': operatorRole,
        'operatorName': operatorName,
        'operatorPhone': operatorPhone,
        'queryId': queryId,
        'parentDocId': parentDocId,
        'remarks': remarks,
      });

      final data = ApiService.tryDecodeJsonMap(response.body);
      final apiMessage = (data?['message'] ?? '').toString();

      if (apiMessage.contains('Query is already resolved.')) {
        if (context.mounted) {
          showCustomMessage(context, apiMessage, true);
        }
        return false;
      }

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final result = ResolveQueryModel.fromJson(data);
        if (result.success) {
          queryProvider?.removeQueryById(queryId);
          if (context.mounted) {
            showCustomMessage(
              context,
              result.message.isNotEmpty
                  ? result.message
                  : 'Query marked as resolved',
              false,
            );
          }
          return true;
        }
        if (context.mounted) {
          showCustomMessage(
            context,
            result.message.isNotEmpty
                ? result.message
                : 'Failed to resolve query',
            true,
          );
        }
        return false;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to resolve query',
            ),
            true,
          );
        }
        return false;
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(e, fallback: 'Failed to resolve query.'),
          true,
        );
      }
      return false;
    } finally {
      _setLoading(false);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
