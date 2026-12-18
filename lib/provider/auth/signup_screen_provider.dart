import 'package:ama_legal_solutions/api/api_service.dart';
import 'package:ama_legal_solutions/api/endpoints.dart';
import 'package:flutter/material.dart';

class SignupProvider extends ChangeNotifier {
  final ApiService _apiService;

  SignupProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  bool _disposed = false;

  // Fields
  String fullName = '';
  String email = '';
  String phoneNumber = '';
  String selectedState = '';
  String queries = '';
  String sourceReference = '';
  String otherSource = '';

  // Error messages
  String? fullNameError;
  String? emailError;
  String? phoneError;
  String? stateError;
  String? sourceError;

  // Loading state
  bool isLoading = false;

  // API result message
  String? resultMessage;
  bool isError = false;

  String countryCode = '+91';
  String get getSelectedCountryCode => countryCode;

  void _safeNotify() {
    if (!_disposed) {
      notifyListeners();
    }
  }

  String normalizeCountryCode(String code) {
    return code.replaceAll(RegExp(r'[^0-9]'), '');
  }

  void setCountryCode(String code) {
    countryCode = code;
    _safeNotify();
  }

  void setMessage(String message, bool error) {
    resultMessage = message;
    isError = error;
    _safeNotify();
  }

  void setFullName(String value) {
    fullName = value;
    fullNameError = null;
    _safeNotify();
  }

  void setEmail(String value) {
    email = value;
    emailError = null;
    _safeNotify();
  }

  void setPhoneNumber(String value) {
    phoneNumber = value;
    phoneError = null;
    _safeNotify();
  }

  void setState(String value) {
    selectedState = value;
    stateError = null;
    _safeNotify();
  }

  void setQueries(String value) {
    queries = value;
    _safeNotify();
  }

  void setSourceReference(String value) {
    sourceReference = value;
    if (value != 'Other') {
      otherSource = '';
    }
    sourceError = null;
    _safeNotify();
  }

  void setOtherSource(String value) {
    otherSource = value;
    sourceError = null;
    _safeNotify();
  }

  bool validateForm() {
    bool isValid = true;

    fullNameError = null;
    emailError = null;
    phoneError = null;
    stateError = null;
    sourceError = null;

    if (fullName.trim().isEmpty) {
      fullNameError = 'Full Name is required';
      isValid = false;
    }

    final trimmedEmail = email.trim();
    if (trimmedEmail.isEmpty) {
      emailError = 'Email is required';
      isValid = false;
    } else if (!RegExp(
      r'^[\w.+\-]+@([\w\-]+\.)+[A-Za-z]{2,}$',
    ).hasMatch(trimmedEmail)) {
      emailError = 'Please enter a valid email address';
      isValid = false;
    }

    final trimmedPhone = phoneNumber.trim();
    if (trimmedPhone.isEmpty) {
      phoneError = 'Phone number is required';
      isValid = false;
    } else if (!RegExp(r'^\d{10}$').hasMatch(trimmedPhone)) {
      phoneError = 'Please enter a valid 10-digit mobile number';
      isValid = false;
    }

    if (selectedState.isEmpty) {
      stateError = 'Please select a state';
      isValid = false;
    }

    if (sourceReference.isEmpty) {
      sourceError = 'Please select a source';
      isValid = false;
    } else if (sourceReference == 'Other' && otherSource.trim().isEmpty) {
      sourceError = 'Please specify the source';
      isValid = false;
    }

    _safeNotify();
    return isValid;
  }

  Map<String, String> getFormData() {
    return {
      'name': fullName.trim(),
      'email': email.trim(),
      'phone': phoneNumber.trim(),
      'state': selectedState,
      'query': queries.trim(),
      'source': sourceReference == 'Other'
          ? otherSource.trim()
          : sourceReference,
      'role': 'user',
    };
  }

  Future<void> submitSignup() async {
    if (isLoading) return;
    isLoading = true;
    resultMessage = null;
    isError = false;
    _safeNotify();

    try {
      final response = await _apiService.post(Endpoints.signup, getFormData());

      if (ApiService.isSuccessStatus(response.statusCode)) {
        setMessage('Signup successful!', false);
      } else {
        setMessage(
          ApiService.extractErrorMessage(
            response,
            fallback: 'Signup failed. Please try again.',
          ),
          true,
        );
      }
    } catch (e) {
      setMessage(
        ApiService.friendlyError(
          e,
          fallback: 'Signup failed. Please try again.',
        ),
        true,
      );
    } finally {
      isLoading = false;
      _safeNotify();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
