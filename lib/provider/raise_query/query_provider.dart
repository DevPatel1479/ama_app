import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/query_model.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class QueryProvider with ChangeNotifier {
  final ApiService _apiService;

  QueryProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  String _activeStatus = 'pending';
  bool _isLoading = false;
  bool _isFileDisputerLoading = false;
  String? _errorMessage;
  int _fetchRequestToken = 0;

  bool get isFileDisputeLoading => _isFileDisputerLoading;
  String? get errorMessage => _errorMessage;

  final Map<String, int> _lastUsedLimitByStatus = {
    'pending': 10,
    'resolved': 10,
  };
  List<QueryModel> _queries = [];
  String? _nextPageCursor;

  final Map<String, List<QueryModel>> _cacheByStatus = {
    'pending': [],
    'resolved': [],
  };
  final Map<String, String?> _nextCursorByStatus = {
    'pending': null,
    'resolved': null,
  };
  String? _successMessage;
  String? get successMessage => _successMessage;

  bool _isFetchingMore = false;
  bool get isFetchingMore => _isFetchingMore;

  bool get isLoading => _isLoading;
  List<QueryModel> get queries => _queries;
  String? get nextPageCursor => _nextPageCursor;

  /// Cursor for the next page of [status], or null when all of it is loaded.
  String? nextCursorFor(String status) => _nextCursorByStatus[status];

  List<QueryModel> get pendingQueries => _cacheByStatus['pending'] ?? const [];
  List<QueryModel> get resolvedQueries =>
      _cacheByStatus['resolved'] ?? const [];

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  set isFetchingMore(bool value) {
    if (_isFetchingMore == value) return;
    _isFetchingMore = value;
    _safeNotify();
  }

  void _setLoading(bool value) {
    _isLoading = value;
    _safeNotify();
  }

  void _setActiveViewFromCache(String status) {
    _activeStatus = status;
    final list = _cacheByStatus[status] ?? [];
    _queries = List<QueryModel>.from(list);
    _nextPageCursor = _nextCursorByStatus[status];
    _safeNotify();
  }

  void _setQueriesForStatus(
    String status,
    List<QueryModel> newQueries, {
    String? nextCursor,
  }) {
    _cacheByStatus[status] = List<QueryModel>.from(newQueries);
    _nextCursorByStatus[status] = nextCursor;
    _setActiveViewFromCache(status);
  }

  void _appendQueriesForStatus(
    String status,
    List<QueryModel> newQueries, {
    String? nextCursor,
  }) {
    final existing = List<QueryModel>.from(_cacheByStatus[status] ?? []);
    final existingIds = existing.map((q) => q.id).toSet();
    final filtered = newQueries
        .where((q) => !existingIds.contains(q.id))
        .toList();
    if (filtered.isNotEmpty) {
      existing.addAll(filtered);
      _cacheByStatus[status] = existing;
      _nextCursorByStatus[status] = nextCursor;
      _setActiveViewFromCache(status);
    } else {
      _nextCursorByStatus[status] = nextCursor;
      if ((_cacheByStatus[status] ?? []).isNotEmpty) {
        _setActiveViewFromCache(status);
      } else {
        _safeNotify();
      }
    }
  }

  List<QueryModel> _mergeQueryLists(
    List<QueryModel> oldList,
    List<QueryModel> newList,
  ) {
    final Map<String, QueryModel> mergedMap = {};
    for (final q in oldList) {
      mergedMap[q.id] = q;
    }
    for (final q in newList) {
      mergedMap[q.id] = q;
    }
    final merged = mergedMap.values.toList();
    merged.sort((a, b) => b.submittedAt.compareTo(a.submittedAt));
    return merged;
  }

  Future<bool> raiseQuery({
    required BuildContext context,
    required String role,
    required String phone,
    required String name,
    required String queryText,
    bool? fileDispute,
    String? selectedService,
    String? customSuccessMessage,
    bool showSuccessToast = true,
  }) async {
    if (_isLoading || _isFileDisputerLoading) return false;
    _setLoading(true);
    try {
      if (fileDispute == true) {
        final userId = '${role}_$phone';

        _isFileDisputerLoading = true;
        _successMessage = null;
        _safeNotify();

        final response = await _apiService.post(Endpoints.fileDispute, {
          'user_id': userId,
          'selected_service': selectedService,
          'query': queryText.trim(),
          'name': name,
        });
        final data = ApiService.tryDecodeJsonMap(response.body);
        if (ApiService.isSuccessStatus(response.statusCode)) {
          _isFileDisputerLoading = false;
          _successMessage =
              customSuccessMessage ??
              ModelParsers.asNullableString(data?['message']) ??
              'Request submitted successfully';
          _safeNotify();
          if (showSuccessToast && context.mounted) {
            showCustomMessage(context, _successMessage!, false);
          }
          return true;
        } else {
          _isFileDisputerLoading = false;
          _successMessage = null;
          _safeNotify();
          if (context.mounted) {
            showCustomMessage(
              context,
              ApiService.extractErrorMessage(
                response,
                fallback: 'Failed to submit request',
              ),
              true,
            );
          }
          return false;
        }
      } else {
        final response = await _apiService.post(Endpoints.raiseUserQuery, {
          'role': role,
          'phone': phone,
          'name': name,
          'query': queryText.trim(),
        });

        final data = ApiService.tryDecodeJsonMap(response.body);

        if (ApiService.isSuccessStatus(response.statusCode) &&
            data?['success'] == true) {
          final payloadMap = ModelParsers.asMap(data?['data']);
          final allocAdv = ModelParsers.asString(
            payloadMap?['alloc_adv'],
            'N/A',
          );
          final allocAdvSecondary = ModelParsers.asString(
            payloadMap?['alloc_adv_secondary'],
            'N/A',
          );

          final queryPreview =
              '${queryText.trim().split(RegExp(r'\s+')).take(3).join(' ')}...';
          final nBody =
              '$queryPreview\n\n'
              'Primary Advocate: $allocAdv\n'
              'Secondary Advocate: $allocAdvSecondary';

          // Best-effort notification to advocates; must NOT fail an already
          // persisted query submission.
          try {
            await _apiService.post(Endpoints.sendNotificationToAllAdvocates, {
              'user_id': '${role}_$phone',
              'n_title': 'Client Query',
              'n_body': nBody,
            });
          } catch (e) {
            if (kDebugMode) {
              debugPrint('Advocate notify warning: $e');
            }
          }

          if (customSuccessMessage != null &&
              showSuccessToast &&
              context.mounted) {
            showCustomMessage(context, customSuccessMessage, false);
          }
          return true;
        } else {
          if (context.mounted) {
            showCustomMessage(
              context,
              ApiService.extractErrorMessage(
                response,
                fallback: 'Failed to submit query',
              ),
              true,
            );
          }
          return false;
        }
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(
            e,
            fallback: 'Could not submit your request. Please try again.',
          ),
          true,
        );
      }
      return false;
    } finally {
      _isFileDisputerLoading = false;
      _setLoading(false);
    }
  }

  Future<Map<String, dynamic>> _fetchPageFromApi({
    required String role,
    required String phone,
    required int limit,
    String? lastDocId,
    String? status,
  }) async {
    final normalizedRole = role.trim().toLowerCase();
    final params = <String, String>{
      'limit': limit.toString(),
      if (normalizedRole != 'admin' && normalizedRole != 'advocate') ...{
        'role': role,
        'phone': phone,
      },
      if (status != null && status.isNotEmpty) 'status': status,
      if (lastDocId != null && lastDocId.isNotEmpty)
        'lastSubmittedAt': lastDocId,
    };

    final url =
        '${Endpoints.getUserQuery}?${Uri(queryParameters: params).query}';
    final response = await _apiService.get(url);
    final data = ApiService.tryDecodeJsonMap(response.body);

    final List<QueryModel> pageQueries = [];
    String? nextCursor;
    final bool ok =
        ApiService.isSuccessStatus(response.statusCode) &&
        data?['success'] == true;

    if (ok && data != null) {
      final rawQueries = ModelParsers.asMapList(data['queries']);
      for (final item in rawQueries) {
        try {
          final map = Map<String, dynamic>.from(item);
          final rawQueryId = (map['queryId'] ?? map['id'] ?? '').toString();
          map['queryId'] = rawQueryId;
          map['id'] = (map['id'] ?? rawQueryId).toString();
          map['alloc_adv'] = (map['alloc_adv'] ?? '').toString();

          final dynamic submittedRaw =
              map['submitted_at'] ?? map['submittedAt'];
          if (submittedRaw is int) {
            map['submitted_at'] = submittedRaw;
          } else if (submittedRaw is String) {
            map['submitted_at'] = int.tryParse(submittedRaw) ?? 0;
          } else if (submittedRaw is Map &&
              submittedRaw.containsKey('_seconds')) {
            map['submitted_at'] = ModelParsers.asInt(submittedRaw['_seconds']);
          } else {
            map['submitted_at'] = 0;
          }

          if (map.containsKey('phone')) map['phone'] = map['phone']?.toString();
          if (map.containsKey('role')) map['role'] = map['role']?.toString();
          if (map.containsKey('parentDocId')) {
            map['parentDocId'] = map['parentDocId']?.toString();
          }
          if (map.containsKey('path')) map['path'] = map['path']?.toString();
          if (map.containsKey('remarks')) {
            map['remarks'] = map['remarks']?.toString();
          }

          if (map['resolved_by'] is Map) {
            final resolved = Map<String, dynamic>.from(
              map['resolved_by'] as Map,
            );
            if (resolved.containsKey('phone')) {
              resolved['phone'] = resolved['phone']?.toString();
            }
            if (resolved.containsKey('role')) {
              resolved['role'] = resolved['role']?.toString();
            }
            if (resolved.containsKey('name')) {
              resolved['name'] = resolved['name']?.toString();
            }
            map['resolved_by'] = resolved;
          }

          pageQueries.add(QueryModel.fromJson(map));
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Failed to parse one query item: $e');
          }
        }
      }

      // The server sends a cursor even after the last page; a page that is not
      // full means there is nothing more to load.
      if (rawQueries.length >= limit) {
        nextCursor = ModelParsers.asNullableString(data['nextPageCursor']);
      }
    }

    return {
      'queries': pageQueries,
      'nextCursor': nextCursor,
      'success': ok,
      'error': ok
          ? null
          : ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to load queries.',
            ),
    };
  }

  Future<void> fetchQueries({
    required BuildContext context,
    required String role,
    required String phone,
    int limit = 10,
    String? lastDocId,
    bool append = false,
    bool reset = false,
    String? status,
    bool silent = false,
  }) async {
    final int requestToken = ++_fetchRequestToken;
    final effectiveStatus = (status == null || status.isEmpty)
        ? 'pending'
        : status;
    _lastUsedLimitByStatus[effectiveStatus] = limit;
    _errorMessage = null;

    if (!append) _setLoading(true);

    try {
      if (reset && (_cacheByStatus[effectiveStatus]?.isNotEmpty ?? false)) {
        final storedLimit = _lastUsedLimitByStatus[effectiveStatus] ?? limit;
        final pagesNeeded =
            ((_cacheByStatus[effectiveStatus]?.length ?? 0) / storedLimit)
                .ceil()
                .clamp(1, 5);

        String? cursor;
        final List<QueryModel> accumulated = [];
        String? finalNextCursor;
        bool anySucceeded = false;

        for (int i = 0; i < pagesNeeded; i++) {
          final result = await _fetchPageFromApi(
            role: role,
            phone: phone,
            limit: storedLimit,
            lastDocId: cursor,
            status: effectiveStatus,
          );
          if (requestToken != _fetchRequestToken) return;
          if (result['success'] != true) {
            _errorMessage = result['error'] as String?;
            break;
          }
          anySucceeded = true;

          final pageItems = result['queries'] as List<QueryModel>;
          accumulated.addAll(pageItems);
          finalNextCursor = result['nextCursor'] as String?;
          cursor = finalNextCursor;
          if (cursor == null || cursor.isEmpty) break;
        }

        if (anySucceeded) {
          _setQueriesForStatus(
            effectiveStatus,
            accumulated,
            nextCursor: finalNextCursor,
          );
        }
      } else {
        final result = await _fetchPageFromApi(
          role: role,
          phone: phone,
          limit: limit,
          lastDocId: lastDocId,
          status: effectiveStatus,
        );
        if (requestToken != _fetchRequestToken) return;

        if (result['success'] == true) {
          final fetchedQueries = result['queries'] as List<QueryModel>;
          final nextCursorStr = result['nextCursor'] as String?;

          if (reset) {
            final merged = _mergeQueryLists(
              _cacheByStatus[effectiveStatus] ?? const [],
              fetchedQueries,
            );
            _setQueriesForStatus(
              effectiveStatus,
              merged,
              nextCursor: nextCursorStr,
            );
          } else if (append) {
            _appendQueriesForStatus(
              effectiveStatus,
              fetchedQueries,
              nextCursor: nextCursorStr,
            );
          } else {
            _setQueriesForStatus(
              effectiveStatus,
              fetchedQueries,
              nextCursor: nextCursorStr,
            );
          }
        } else {
          _errorMessage = result['error'] as String?;
        }
      }
    } catch (e) {
      if (requestToken != _fetchRequestToken) return;
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Failed to load queries.',
      );
      _errorMessage = msg;
      if (!silent && context.mounted) {
        showCustomMessage(context, msg, true);
      }
    } finally {
      if (requestToken == _fetchRequestToken && !append) {
        _setLoading(false);
      } else {
        _safeNotify();
      }
    }
  }

  void clearAllCaches({String activeStatus = 'pending'}) {
    _fetchRequestToken++;
    _cacheByStatus['pending'] = [];
    _cacheByStatus['resolved'] = [];
    _nextCursorByStatus['pending'] = null;
    _nextCursorByStatus['resolved'] = null;
    _activeStatus = activeStatus;
    _queries = [];
    _nextPageCursor = null;
    _errorMessage = null;
    _successMessage = null;
    _isFetchingMore = false;
    _isLoading = false;
    _isFileDisputerLoading = false;
    _safeNotify();
  }

  void upsertQueryInCache(QueryModel q) {
    final status = q.status.isEmpty ? 'pending' : q.status;
    final other = status == 'pending' ? 'resolved' : 'pending';

    _cacheByStatus[other] = (_cacheByStatus[other] ?? [])
        .where((x) => x.id != q.id)
        .toList();

    final list = List<QueryModel>.from(_cacheByStatus[status] ?? []);
    final idx = list.indexWhere((x) => x.id == q.id);
    if (idx >= 0) {
      list[idx] = q;
    } else {
      list.insert(0, q);
    }
    _cacheByStatus[status] = list;

    if (_activeStatus == status) {
      _setActiveViewFromCache(status);
    } else {
      _safeNotify();
    }
  }

  void removeQueryById(String id) {
    var changed = false;
    _cacheByStatus.forEach((k, list) {
      final before = list.length;
      list.removeWhere((x) => x.id == id);
      if (list.length != before) changed = true;
      _cacheByStatus[k] = list;
    });
    if (changed) {
      _setActiveViewFromCache(_activeStatus);
    }
  }

  void moveQueryToStatusLocally(
    String id,
    String newStatus,
    QueryModel? updatedModel,
  ) {
    removeQueryById(id);
    if (updatedModel != null) {
      upsertQueryInCache(updatedModel);
    } else {
      _setActiveViewFromCache(_activeStatus);
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
