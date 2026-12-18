// lib/provider/ama/question_provider.dart
import 'dart:async';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/question_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

class QuestionProvider extends ChangeNotifier {
  final ApiService apiService;

  QuestionProvider({required this.apiService});

  static const int _maxRealtimeSubscriptions = 30;

  bool _disposed = false;
  final List<Question> _questions = [];
  List<Question> get questions => List.unmodifiable(_questions);
  final List<Question> _searchResults = [];
  List<Question> get searchResults => List.unmodifiable(_searchResults);
  bool _isSearching = false;
  bool get isSearching => _isSearching;

  String? _searchLastVisible;
  bool _searchHasMore = true;
  bool get searchHasMore => _searchHasMore;

  String _currentSearchTerm = '';
  String get currentSearchTerm => _currentSearchTerm;
  bool _isLoading = false;
  bool get isLoading => _isLoading;
  bool _isSilentFetching = false;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  String? _lastVisible;
  bool _hasMore = true;
  bool get hasMore => _hasMore;

  // Subscriptions for per-document realtime updates (bounded LRU-style map)
  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
  _docSubscriptions = {};

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// --- Public API methods ---

  Future<void> searchQuestions(
    BuildContext context, {
    required String term,
    bool reset = false,
  }) async {
    if (_isSearching && !reset) return;

    final trimmedTerm = term.trim();
    if (reset) {
      _searchLastVisible = null;
      _searchResults.clear();
      _searchHasMore = true;
      _currentSearchTerm = trimmedTerm;
    }

    if (trimmedTerm.isEmpty || !_searchHasMore) {
      _safeNotify();
      return;
    }

    _isSearching = true;
    _safeNotify();

    try {
      final params = <String, String>{
        'term': trimmedTerm,
        'limit': '10',
        if (_searchLastVisible != null && _searchLastVisible!.isNotEmpty)
          'lastVisible': _searchLastVisible!,
      };
      final url =
          '${Endpoints.searchQuestions}?${Uri(queryParameters: params).query}';

      final response = await apiService.get(url);
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final rawList = ModelParsers.asMapList(data['questions']);
        if (rawList.isNotEmpty) {
          final fetched = rawList.map(Question.fromJson).toList();
          final existingIds = _searchResults.map((q) => q.id).toSet();
          _searchResults.addAll(
            fetched.where((q) => !existingIds.contains(q.id)),
          );
          _searchLastVisible = ModelParsers.asNullableString(
            data['lastVisible'],
          );
          _searchHasMore =
              _searchLastVisible != null && _searchLastVisible!.isNotEmpty;
        } else {
          _searchHasMore = false;
        }
      } else if (response.statusCode == 404) {
        // Backend returns 404 when no matching questions are found
        _searchHasMore = false;
      } else {
        _searchHasMore = false;
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to search questions.',
            ),
            true,
          );
        }
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(e, fallback: 'Failed to search questions.'),
          true,
        );
      }
    } finally {
      _isSearching = false;
      _safeNotify();
    }
  }

  /// Fetch paginated questions from your REST API
  Future<void> fetchQuestions(
    BuildContext context, {
    bool reset = false,
  }) async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;

    if (reset) {
      _lastVisible = null;
      _questions.clear();
      _hasMore = true;
      await _cancelAllDocSubscriptions();
    }
    _safeNotify();

    try {
      final params = <String, String>{
        'limit': '10',
        if (_lastVisible != null && _lastVisible!.isNotEmpty)
          'lastVisible': _lastVisible!,
      };
      final url =
          '${Endpoints.getAllQuestions}?${Uri(queryParameters: params).query}';

      final response = await apiService.get(url);
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final rawList = ModelParsers.asMapList(data['questions']);
        if (rawList.isNotEmpty) {
          final fetchedQuestions = rawList.map(Question.fromJson).toList();
          for (final q in fetchedQuestions) {
            _upsertLocal(q);
          }
          _lastVisible = ModelParsers.asNullableString(data['lastVisible']);
          _hasMore = _lastVisible != null && _lastVisible!.isNotEmpty;

          final newIds = fetchedQuestions.map((q) => q.id).toList();
          _subscribeToDocIds(newIds);
        } else {
          _hasMore = false;
        }
      } else {
        final msg = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to load questions.',
        );
        _errorMessage = msg;
        if (context.mounted) {
          showCustomMessage(context, msg, true);
        }
      }
    } catch (e) {
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Failed to load questions.',
      );
      _errorMessage = msg;
      if (context.mounted) {
        showCustomMessage(context, msg, true);
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Fetch only (silently) used for background updates (no loading state)
  Future<void> fetchQuestionsSilently(
    BuildContext context, {
    bool reset = false,
  }) async {
    if (_isSilentFetching || _isLoading) return;
    _isSilentFetching = true;

    if (reset) {
      _lastVisible = null;
      _questions.clear();
      _hasMore = true;
      await _cancelAllDocSubscriptions();
    }

    try {
      final params = <String, String>{
        'limit': '10',
        if (_lastVisible != null && _lastVisible!.isNotEmpty)
          'lastVisible': _lastVisible!,
      };
      final url =
          '${Endpoints.getAllQuestions}?${Uri(queryParameters: params).query}';

      final response = await apiService.get(url);
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final rawList = ModelParsers.asMapList(data['questions']);
        if (rawList.isNotEmpty) {
          final fetchedQuestions = rawList.map(Question.fromJson).toList();
          for (final q in fetchedQuestions) {
            _upsertLocal(q);
          }
          _lastVisible = ModelParsers.asNullableString(data['lastVisible']);
          _hasMore = _lastVisible != null && _lastVisible!.isNotEmpty;

          final newIds = fetchedQuestions.map((q) => q.id).toList();
          _subscribeToDocIds(newIds);
        } else {
          _hasMore = false;
        }
      }
    } catch (_) {
      // silent background refresh
    } finally {
      _isSilentFetching = false;
      _safeNotify();
    }
  }

  /// Create a new question (returns true when created with HTTP 2xx)
  Future<bool> createQuestion(
    BuildContext context, {
    required String userId,
    required String userName,
    required String userRole,
    required String phone,
    String? profileImgUrl,
    required String content,
  }) async {
    if (_isLoading) return false;
    _isLoading = true;
    _safeNotify();

    try {
      final body = {
        'userId': userId,
        'userName': userName,
        'userRole': userRole,
        'phone': phone,
        'profileImgUrl': profileImgUrl,
        'content': content.trim(),
      };

      final response = await apiService.post(Endpoints.createQuestion, body);
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final q = Question.fromJson(data);
        _upsertLocal(q);
        _subscribeToDocIds([q.id]);
        if (context.mounted) {
          showCustomMessage(context, 'Question added successfully', false);
        }
        return true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to add question',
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
          ApiService.friendlyError(e, fallback: 'Failed to add question.'),
          true,
        );
      }
      return false;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Add answer to a question (includes questionOwnerPhone so notifications fire)
  Future<bool> addAnswer(
    BuildContext context, {
    required String questionId,
    required String content,
    required String answeredBy,
    required String role,
    String? questionOwnerPhone,
  }) async {
    if (_isLoading) return false;
    _isLoading = true;
    _safeNotify();

    try {
      final existingIdx = _questions.indexWhere((q) => q.id == questionId);
      final ownerPhone =
          questionOwnerPhone ??
          (existingIdx != -1 ? _questions[existingIdx].phone : '');

      final body = {
        'content': content.trim(),
        'answeredBy': answeredBy,
        'role': role,
        if (ownerPhone.trim().isNotEmpty)
          'questionOwnerPhone': ownerPhone.trim(),
      };
      final response = await apiService.post(
        Endpoints.addAnswer(questionId),
        body,
      );
      final data = ApiService.tryDecodeJsonMap(response.body);
      final answerMap = ModelParsers.asMap(data?['answer']);

      if (ApiService.isSuccessStatus(response.statusCode) &&
          answerMap != null) {
        final index = _questions.indexWhere((q) => q.id == questionId);
        if (index != -1) {
          _questions[index] = _questions[index].copyWith(
            answer: Answer.fromJson(answerMap),
          );
        }
        if (context.mounted) {
          showCustomMessage(context, 'Answer added successfully', false);
        }
        return true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to add answer',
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
          ApiService.friendlyError(e, fallback: 'Failed to add answer.'),
          true,
        );
      }
      return false;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  void _upsertLocal(Question q) {
    final idx = _questions.indexWhere((x) => x.id == q.id);
    if (idx == -1) {
      _questions.insert(0, q);
    } else {
      _questions[idx] = q;
    }
    _questions.sort((a, b) => b.timestamp.compareTo(a.timestamp));
  }

  void upsertQuestion(Question q) {
    _upsertLocal(q);
    _safeNotify();
  }

  void removeQuestionById(String id) {
    final before = _questions.length;
    _questions.removeWhere((q) => q.id == id);
    _searchResults.removeWhere((q) => q.id == id);
    if (_questions.length != before) {
      _safeNotify();
    }
    _unsubscribeDocId(id);
  }

  /// --- Bounded realtime per-document subscriptions ---

  void _subscribeToDocIds(List<String> ids) {
    if (_disposed) return;
    for (final id in ids) {
      if (id.isEmpty || _docSubscriptions.containsKey(id)) continue;

      // Enforce cap on open per-document streams to prevent unbounded leaks
      while (_docSubscriptions.length >= _maxRealtimeSubscriptions) {
        final oldestKey = _docSubscriptions.keys.first;
        _unsubscribeDocId(oldestKey);
      }

      final sub = FirebaseFirestore.instance
          .collection('questions')
          .doc(id)
          .snapshots()
          .listen(
            (docSnap) {
              if (_disposed) return;
              if (!docSnap.exists) {
                removeQuestionById(id);
                return;
              }

              final data = docSnap.data() ?? <String, dynamic>{};
              final map = <String, dynamic>{
                'id': docSnap.id,
                'userId': data['userId'],
                'userName': data['userName'],
                'userRole': data['userRole'],
                'phone': data['phone'],
                'profileImgUrl': data['profileImgUrl'],
                'selected_service': data['selected_service'],
                'content': data['content'],
                'timestamp': ModelParsers.asEpochMillis(data['timestamp']),
                'answer': data['answer'],
                'commentsCount': data['commentsCount'] ?? 0,
              };

              try {
                final q = Question.fromJson(map);
                upsertQuestion(q);
              } catch (_) {}
            },
            onError: (Object error) {
              if (kDebugMode) {
                debugPrint('Question doc listener error ($id): $error');
              }
            },
          );

      _docSubscriptions[id] = sub;
    }
  }

  void _unsubscribeDocId(String id) {
    final sub = _docSubscriptions.remove(id);
    unawaited(sub?.cancel());
  }

  Future<void> _cancelAllDocSubscriptions() async {
    final subs = _docSubscriptions.values.toList();
    _docSubscriptions.clear();
    for (final sub in subs) {
      await sub.cancel();
    }
  }

  void clearSearch() {
    _searchResults.clear();
    _searchLastVisible = null;
    _searchHasMore = true;
    _currentSearchTerm = '';
    _safeNotify();
  }

  void clearAll() {
    unawaited(_cancelAllDocSubscriptions());
    _questions.clear();
    _searchResults.clear();
    _lastVisible = null;
    _searchLastVisible = null;
    _hasMore = true;
    _searchHasMore = true;
    _currentSearchTerm = '';
    _errorMessage = null;
    _isLoading = false;
    _isSearching = false;
    _isSilentFetching = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_cancelAllDocSubscriptions());
    super.dispose();
  }
}
