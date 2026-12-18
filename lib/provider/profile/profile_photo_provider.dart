import 'dart:io';

import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:flutter/material.dart';

class ProfileProvider with ChangeNotifier {
  final ApiService _apiService;

  ProfileProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;
  String? _profilePhotoUrl;
  bool _isLoading = false;
  bool _isUpdating = false;
  bool _hasProfilePhoto = false;
  int _photoVersion = 0;

  String? get profilePhotoUrl => _profilePhotoUrl;
  bool get isLoading => _isLoading;
  bool get isUpdating => _isUpdating;
  bool get hasProfilePhoto => _hasProfilePhoto;
  int get photoVersion => _photoVersion;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  String _cacheKey(String phone, String role) =>
      'profile_photo_url_${role.trim().toLowerCase()}_${phone.trim()}';

  /// Fetch profile photo
  Future<void> fetchProfilePhoto(
    BuildContext context, {
    required String phone,
    required String role,
    bool forceRefresh = false,
  }) async {
    if (_isLoading) return;
    final trimmedPhone = phone.trim();
    final trimmedRole = role.trim();
    if (trimmedPhone.isEmpty || trimmedRole.isEmpty) return;

    _isLoading = true;
    _safeNotify();

    try {
      final cacheKey = _cacheKey(trimmedPhone, trimmedRole);
      final cachedUrl = await LocalStorageHelper.getString(cacheKey);

      if (!forceRefresh &&
          cachedUrl != null &&
          cachedUrl.startsWith('https://')) {
        _profilePhotoUrl = cachedUrl;
        _hasProfilePhoto = true;
        return;
      }

      final response = await _apiService.post(Endpoints.getProfilePhoto, {
        'phone': trimmedPhone,
        'role': trimmedRole,
      });

      final data = ApiService.tryDecodeJsonMap(response.body);
      final imgUrl = data?['profile_img']?.toString().trim();

      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true &&
          imgUrl != null &&
          imgUrl.isNotEmpty) {
        _profilePhotoUrl = imgUrl;
        _hasProfilePhoto = true;
        await LocalStorageHelper.saveString(cacheKey, imgUrl);
        await LocalStorageHelper.saveString('profile_photo_url', imgUrl);
      } else {
        _profilePhotoUrl = null;
        _hasProfilePhoto = false;
      }
    } catch (e) {
      if (context.mounted) {
        showCustomMessage(
          context,
          ApiService.friendlyError(
            e,
            fallback: 'Failed to load profile photo.',
          ),
          true,
        );
      }
    } finally {
      _isLoading = false;
      _safeNotify();
    }
  }

  /// Upload new profile photo
  Future<bool> uploadProfilePhoto(
    BuildContext context, {
    required String phone,
    required String role,
    required File photo,
  }) async {
    if (_isUpdating) return false;
    _isUpdating = true;
    _safeNotify();

    try {
      final response = await _apiService.postMultipart(
        url: Endpoints.uploadProfilePhoto,
        fields: {'phone': phone.trim(), 'role': role.trim()},
        fileField: 'profile_photo',
        filePath: photo.path,
      );

      final data = ApiService.tryDecodeJsonMap(response.body);
      final imgUrl = data?['profile_img']?.toString().trim();

      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true &&
          imgUrl != null &&
          imgUrl.isNotEmpty) {
        _profilePhotoUrl = imgUrl;
        _hasProfilePhoto = true;
        _photoVersion++;

        final cacheKey = _cacheKey(phone, role);
        await LocalStorageHelper.saveString(cacheKey, imgUrl);
        await LocalStorageHelper.saveString('profile_photo_url', imgUrl);
        _safeNotify();
        if (context.mounted) {
          showCustomMessage(
            context,
            'Profile photo uploaded successfully!',
            false,
          );
        }
        return true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to upload profile photo',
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
          ApiService.friendlyError(
            e,
            fallback: 'Failed to upload profile photo.',
          ),
          true,
        );
      }
      return false;
    } finally {
      _isUpdating = false;
      _safeNotify();
    }
  }

  /// Update (replace) profile photo
  Future<bool> updateProfilePhoto(
    BuildContext context, {
    required String phone,
    required String role,
    required File newPhoto,
  }) async {
    if (_isUpdating) return false;
    _isUpdating = true;
    _safeNotify();

    try {
      final response = await _apiService.postMultipart(
        url: Endpoints.updateProfilePhoto,
        fields: {'phone': phone.trim(), 'role': role.trim()},
        fileField: 'profile_photo',
        filePath: newPhoto.path,
      );

      final data = ApiService.tryDecodeJsonMap(response.body);
      final imgUrl = data?['profile_img']?.toString().trim();

      if (ApiService.isSuccessStatus(response.statusCode) &&
          data?['success'] == true &&
          imgUrl != null &&
          imgUrl.isNotEmpty) {
        _profilePhotoUrl = imgUrl;
        _hasProfilePhoto = true;
        _photoVersion++;

        final cacheKey = _cacheKey(phone, role);
        await LocalStorageHelper.saveString(cacheKey, imgUrl);
        await LocalStorageHelper.saveString('profile_photo_url', imgUrl);
        _safeNotify();

        if (context.mounted) {
          showCustomMessage(
            context,
            'Profile photo updated successfully!',
            false,
          );
        }
        return true;
      } else {
        if (context.mounted) {
          showCustomMessage(
            context,
            ApiService.extractErrorMessage(
              response,
              fallback: 'Failed to update profile photo',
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
          ApiService.friendlyError(
            e,
            fallback: 'Failed to update profile photo.',
          ),
          true,
        );
      }
      return false;
    } finally {
      _isUpdating = false;
      _safeNotify();
    }
  }

  void clear() {
    _profilePhotoUrl = null;
    _hasProfilePhoto = false;
    _isLoading = false;
    _isUpdating = false;
    _photoVersion = 0;
    _safeNotify();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
