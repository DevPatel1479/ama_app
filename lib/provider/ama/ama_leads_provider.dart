// ama_leads_provider.dart
import 'dart:async' show Timer;

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/firebase/ama_crm_firebase.dart';
import 'package:ama_legal_solutions/models/ama_lead_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:flutter/foundation.dart';

class AmaLeadsProvider extends ChangeNotifier {
  final ApiService _apiService;

  AmaLeadsProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  int _requestToken = 0;

  List<AmaLeadModel> _leads = [];
  bool _isLoading = false;
  bool _isFetchingMore = false;
  bool _hasMore = true;
  String? _nextCursorId;
  String _currentName = '';
  String _search = '';
  String? _errorMessage;
  Timer? _debounce;

  bool _hasLoadedOnce = false;
  bool get hasLoadedOnce => _hasLoadedOnce;

  List<AmaLeadModel> get leads => _leads;
  bool get isLoading => _isLoading;
  bool get isFetchingMore => _isFetchingMore;
  bool get hasMore => _hasMore;
  String get search => _search;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Debounced search (resets to first page)
  void setSearch(String value, {bool isAdmin = false}) {
    _search = value;
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (_disposed) return;
      if (isAdmin) {
        fetchAdminLeads(reset: true, search: _search);
      } else {
        fetchLeads(name: _currentName, search: _search, reset: true);
      }
    });
  }

  Future<void> ensureCrmFirebaseReady() async {
    try {
      await AmaCrmFirebase.getFirestore();
    } catch (e) {
      if (kDebugMode) {
        debugPrint('AmaCrmFirebase init warning: $e');
      }
    }
  }

  /// General fetch for assigned user (reset=true clears list)
  Future<void> fetchLeads({
    required String name,
    int limit = 20,
    String? search,
    bool reset = true,
  }) async {
    if (_isLoading && !reset) return;

    final int token = ++_requestToken;
    _isLoading = true;
    _errorMessage = null;
    _currentName = name;
    if (search != null) _search = search;

    if (reset) {
      _hasMore = true;
      _nextCursorId = null;
      _leads.clear();
    }
    _safeNotify();

    try {
      final url = Endpoints.fetchAmaLeads(
        name,
        limit,
        reset ? null : _nextCursorId,
        search: _search,
      );

      final res = await _apiService.get(url);
      if (token != _requestToken) return;

      final decoded = ApiService.tryDecodeJsonMap(res.body);
      if (ApiService.isSuccessStatus(res.statusCode) && decoded != null) {
        final fetched = ModelParsers.asMapList(
          decoded['data'],
        ).map(AmaLeadModel.fromJson).toList();

        if (reset) {
          _leads = fetched;
        } else {
          final existingIds = _leads.map((e) => e.id).toSet();
          _leads.addAll(fetched.where((e) => !existingIds.contains(e.id)));
        }

        _nextCursorId = ModelParsers.asNullableString(decoded['nextCursorId']);
        _hasMore = ModelParsers.asBool(decoded['hasMore']);
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          res,
          fallback: 'Failed to load leads.',
        );
        _hasMore = false;
      }
    } catch (e) {
      if (token != _requestToken) return;
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load leads.',
      );
      _hasMore = false;
    } finally {
      if (token == _requestToken) {
        _isLoading = false;
        _hasLoadedOnce = true;
        _safeNotify();
      }
    }
  }

  /// Pagination for non-admin flow
  Future<void> fetchMore({int limit = 20}) async {
    if (_isLoading || _isFetchingMore || !_hasMore) return;

    final int token = _requestToken;
    _isFetchingMore = true;
    _safeNotify();

    try {
      final url = Endpoints.fetchAmaLeads(
        _currentName,
        limit,
        _nextCursorId,
        search: _search,
      );

      final res = await _apiService.get(url);
      if (token != _requestToken) return;

      final decoded = ApiService.tryDecodeJsonMap(res.body);
      if (ApiService.isSuccessStatus(res.statusCode) && decoded != null) {
        final fetched = ModelParsers.asMapList(
          decoded['data'],
        ).map(AmaLeadModel.fromJson).toList();
        final existingIds = _leads.map((e) => e.id).toSet();
        _leads.addAll(fetched.where((e) => !existingIds.contains(e.id)));

        _nextCursorId = ModelParsers.asNullableString(decoded['nextCursorId']);
        _hasMore = ModelParsers.asBool(decoded['hasMore']);
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          res,
          fallback: 'Failed to load more leads.',
        );
        _hasMore = false;
      }
    } catch (e) {
      if (token != _requestToken) return;
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load more leads.',
      );
    } finally {
      if (token == _requestToken) {
        _isFetchingMore = false;
        _safeNotify();
      }
    }
  }

  /// Fetch leads as admin (fetches ALL leads).
  Future<void> fetchAdminLeads({
    int limit = 20,
    String? search,
    bool reset = true,
  }) async {
    if (_isLoading && !reset) return;

    final int token = ++_requestToken;
    _isLoading = true;
    _errorMessage = null;
    if (search != null) _search = search;

    if (reset) {
      _hasMore = true;
      _nextCursorId = null;
      _leads.clear();
    }
    _safeNotify();

    try {
      final url = Endpoints.fetchAmaLeadsAdmin(
        limit,
        reset ? null : _nextCursorId,
        search: _search,
      );
      final res = await _apiService.get(url);
      if (token != _requestToken) return;

      final decoded = ApiService.tryDecodeJsonMap(res.body);
      if (ApiService.isSuccessStatus(res.statusCode) && decoded != null) {
        final fetched = ModelParsers.asMapList(
          decoded['data'],
        ).map(AmaLeadModel.fromJson).toList();

        if (reset) {
          _leads = fetched;
        } else {
          final existingIds = _leads.map((e) => e.id).toSet();
          _leads.addAll(fetched.where((e) => !existingIds.contains(e.id)));
        }

        _nextCursorId = ModelParsers.asNullableString(decoded['nextCursorId']);
        _hasMore = ModelParsers.asBool(decoded['hasMore']);
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          res,
          fallback: 'Failed to load admin leads.',
        );
        _hasMore = false;
      }
    } catch (e) {
      if (token != _requestToken) return;
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load admin leads.',
      );
      _hasMore = false;
    } finally {
      if (token == _requestToken) {
        _isLoading = false;
        _hasLoadedOnce = true;
        _safeNotify();
      }
    }
  }

  /// Pagination for admin mode
  Future<void> fetchMoreAdmin({int limit = 20}) async {
    if (_isLoading || _isFetchingMore || !_hasMore) return;

    final int token = _requestToken;
    _isFetchingMore = true;
    _safeNotify();

    try {
      final url = Endpoints.fetchAmaLeadsAdmin(
        limit,
        _nextCursorId,
        search: _search,
      );
      final res = await _apiService.get(url);
      if (token != _requestToken) return;

      final decoded = ApiService.tryDecodeJsonMap(res.body);
      if (ApiService.isSuccessStatus(res.statusCode) && decoded != null) {
        final fetched = ModelParsers.asMapList(
          decoded['data'],
        ).map(AmaLeadModel.fromJson).toList();
        final existingIds = _leads.map((e) => e.id).toSet();
        _leads.addAll(fetched.where((e) => !existingIds.contains(e.id)));

        _nextCursorId = ModelParsers.asNullableString(decoded['nextCursorId']);
        _hasMore = ModelParsers.asBool(decoded['hasMore']);
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          res,
          fallback: 'Failed to load more leads.',
        );
        _hasMore = false;
      }
    } catch (e) {
      if (token != _requestToken) return;
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load more leads.',
      );
    } finally {
      if (token == _requestToken) {
        _isFetchingMore = false;
        _safeNotify();
      }
    }
  }

  /// Reset provider fully
  void reset() {
    _requestToken++;
    _debounce?.cancel();
    _leads.clear();
    _nextCursorId = null;
    _hasMore = true;
    _isLoading = false;
    _isFetchingMore = false;
    _hasLoadedOnce = false;
    _errorMessage = null;
    _search = '';
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }
}
