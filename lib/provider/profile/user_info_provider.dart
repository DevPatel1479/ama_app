import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/leads_model.dart';
import 'package:ama_legal_solutions/models/model_parsers.dart';
import 'package:ama_legal_solutions/models/update_user_response.dart';
import 'package:ama_legal_solutions/models/user_complete_info_model.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:flutter/material.dart';

class UserInfoProvider with ChangeNotifier {
  final ApiService _apiService;

  UserInfoProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  bool _isLoading = false;
  bool _isFetching = false;
  bool _isUpdating = false;
  String? _errorMessage;
  String? _error;

  UserCompleteInfoModel? _userInfo;
  LeadsResponseModel? _leadsInfo;

  bool get isFetching => _isFetching;
  bool get isUpdating => _isUpdating;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  UserCompleteInfoModel? get userInfo => _userInfo;
  LeadsResponseModel? get leadsInfo => _leadsInfo;
  String? get error => _error;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  Future<void> fetchUserInfo(
    BuildContext context,
    bool onlyBankInfoFetching, {
    bool silent = false,
  }) async {
    if (_isLoading) return;
    if (!silent) {
      _userInfo = null;
      _leadsInfo = null;
    }
    _error = null;
    _errorMessage = null;
    _isLoading = true;
    _safeNotify();

    try {
      final phone = (await LocalStorageHelper.getString('userPhone') ?? '')
          .trim();
      if (phone.isEmpty) {
        _error = 'Phone not found';
        if (!silent && context.mounted) {
          showCustomMessage(context, 'Phone not found', true);
        }
        return;
      }

      if (_userInfo != null && _userInfo!.phone != phone) {
        _userInfo = null;
      }

      final response = await _apiService.post(Endpoints.getUserCompleteInfo, {
        'phone': phone,
      });

      final data = ApiService.tryDecodeJsonMap(response.body);
      final payload = ModelParsers.asMap(data?['data']);
      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true &&
          payload != null) {
        _userInfo = UserCompleteInfoModel.fromJson(payload);
      } else {
        final msg = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to fetch user info',
        );
        _error = msg;
        _errorMessage = msg;
        if (!silent && context.mounted) {
          showCustomMessage(context, msg, true);
        }
      }
    } catch (e) {
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Failed to fetch user info.',
      );
      _error = msg;
      _errorMessage = msg;
      if (!silent && context.mounted) {
        showCustomMessage(context, msg, true);
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Get Lead by phone (GET /api/leads/:phone)
  Future<LeadsResponseModel> getLeadByPhone(BuildContext context) async {
    if (_isFetching) {
      return _leadsInfo ??
          LeadsResponseModel(success: false, message: 'Already loading');
    }
    _isFetching = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final phone = (await LocalStorageHelper.getString('userPhone') ?? '')
          .trim();

      if (phone.isEmpty) {
        _errorMessage = 'Phone not found';
        if (context.mounted) {
          showCustomMessage(context, 'Phone not found', true);
        }
        return LeadsResponseModel(success: false, message: 'Phone not found');
      }

      final response = await _apiService.get(Endpoints.getLeadByPhone(phone));
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final leadResponse = LeadsResponseModel.fromJson(data);
        if (leadResponse.success && leadResponse.data != null) {
          _leadsInfo = leadResponse;
        } else {
          final msg = leadResponse.message.isNotEmpty
              ? leadResponse.message
              : 'Failed to fetch profile';
          _errorMessage = msg;
          if (context.mounted) {
            showCustomMessage(context, msg, true);
          }
        }
        return leadResponse;
      } else {
        final msg = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to fetch profile',
        );
        _errorMessage = msg;
        if (context.mounted) {
          showCustomMessage(context, msg, true);
        }
        return LeadsResponseModel(success: false, message: msg);
      }
    } catch (e) {
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Failed to fetch profile.',
      );
      _errorMessage = msg;
      if (context.mounted) {
        showCustomMessage(context, msg, true);
      }
      return LeadsResponseModel(success: false, message: msg);
    } finally {
      _isFetching = false;
      _safeNotify();
    }
  }

  /// Update user data (PUT /api/leads/update)
  Future<UpdateUserResponse> updateUserData(
    BuildContext context, {
    required String phone,
    String? name,
    String? email,
    String? state,
  }) async {
    if (_isUpdating) {
      return UpdateUserResponse(success: false, message: 'Update in progress');
    }
    _isUpdating = true;
    _errorMessage = null;
    _safeNotify();

    try {
      final Map<String, dynamic> body = {'phone': phone.trim()};
      if (name != null && name.trim().isNotEmpty) body['name'] = name.trim();
      if (email != null && email.trim().isNotEmpty) {
        body['email'] = email.trim();
      }
      if (state != null && state.trim().isNotEmpty) {
        body['state'] = state.trim();
      }

      final response = await _apiService.put(Endpoints.updateUserData, body);
      final data = ApiService.tryDecodeJsonMap(response.body);

      if (ApiService.isSuccessStatus(response.statusCode) && data != null) {
        final updateResponse = UpdateUserResponse.fromJson(data);
        if (updateResponse.success) {
          final updatedName = name?.trim().isNotEmpty == true
              ? name!.trim()
              : _leadsInfo?.data?.name;
          final updatedEmail = email?.trim().isNotEmpty == true
              ? email!.trim()
              : _leadsInfo?.data?.email;
          final updatedState = state?.trim().isNotEmpty == true
              ? state!.trim()
              : _leadsInfo?.data?.state;

          if (_leadsInfo?.data != null) {
            final updatedLead = _leadsInfo!.data!.copyWith(
              name: updatedName,
              email: updatedEmail,
              state: updatedState,
            );
            _leadsInfo = LeadsResponseModel(
              success: true,
              message: updateResponse.message,
              data: updatedLead,
            );
          }

          if (updatedName != null && updatedName.isNotEmpty) {
            updateGlobalUserName(updatedName);
            await LocalStorageHelper.saveString('userName', updatedName);
          }
          if (updatedEmail != null && updatedEmail.isNotEmpty) {
            updateGlobalUserEmail(updatedEmail);
            await LocalStorageHelper.saveString('userEmail', updatedEmail);
          }

          if (context.mounted) {
            showCustomMessage(
              context,
              updateResponse.message.isNotEmpty
                  ? updateResponse.message
                  : 'User updated successfully',
              false,
            );
          }
        } else {
          final msg = updateResponse.message.isNotEmpty
              ? updateResponse.message
              : 'Failed to update profile';
          _errorMessage = msg;
          if (context.mounted) {
            showCustomMessage(context, msg, true);
          }
        }
        return updateResponse;
      } else {
        final msg = ApiService.extractErrorMessage(
          response,
          fallback: 'Failed to update profile',
        );
        _errorMessage = msg;
        if (context.mounted) {
          showCustomMessage(context, msg, true);
        }
        return UpdateUserResponse(success: false, message: msg);
      }
    } catch (e) {
      final msg = ApiService.friendlyError(
        e,
        fallback: 'Failed to update profile.',
      );
      _errorMessage = msg;
      if (context.mounted) {
        showCustomMessage(context, msg, true);
      }
      return UpdateUserResponse(success: false, message: msg);
    } finally {
      _isUpdating = false;
      _safeNotify();
    }
  }

  void clear() {
    _userInfo = null;
    _leadsInfo = null;
    _error = null;
    _errorMessage = null;
    _isLoading = false;
    _isFetching = false;
    _isUpdating = false;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
