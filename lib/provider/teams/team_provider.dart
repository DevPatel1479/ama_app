import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/team_member_model.dart';
import 'package:flutter/foundation.dart';

class TeamProvider extends ChangeNotifier {
  final ApiService apiService;

  TeamProvider({required this.apiService});

  bool _disposed = false;
  final List<TeamMember> _members = [];
  List<TeamMember> get members => _members;

  int _page = 1;
  final int _limit = 10;
  int _totalPages = 1;

  bool _isLoading = false;
  bool get isLoading => _isLoading;

  bool _hasMore = true;
  bool get hasMore => _hasMore;

  String? _errorMessage;
  String? get errorMessage => _errorMessage;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  /// Fetch team members with pagination
  Future<void> fetchTeam({bool refresh = false}) async {
    if (_isLoading) return;

    if (refresh) {
      _page = 1;
      _members.clear();
      _hasMore = true;
      _errorMessage = null;
    }

    if (!_hasMore) return;

    _isLoading = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final url = '${Endpoints.getTeamMembers}?page=$_page&limit=$_limit';
      final response = await apiService.get(url);

      if (ApiService.isSuccessStatus(response.statusCode)) {
        final jsonData = ApiService.tryDecodeJsonMap(response.body);
        if (jsonData != null) {
          final fetchedMembers = ModelParsers.asMapList(
            jsonData['data'],
          ).map(TeamMember.fromJson).toList();

          final existingIds = _members.map((m) => m.id).toSet();
          _members.addAll(
            fetchedMembers.where((m) => !existingIds.contains(m.id)),
          );

          _totalPages = ModelParsers.asInt(jsonData['totalPages'], 1);
          _hasMore = _page < _totalPages && fetchedMembers.isNotEmpty;
          _page++;
        } else {
          _errorMessage = 'Unexpected server response.';
          _hasMore = false;
        }
      } else {
        _errorMessage = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to load team data.',
        );
        _hasMore = false;
      }
    } catch (e) {
      _errorMessage = ApiService.friendlyError(
        e,
        fallback: 'Failed to load team data.',
      );
      _hasMore = false;
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
