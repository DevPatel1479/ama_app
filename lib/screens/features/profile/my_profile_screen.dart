import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/config/constants/form_data.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/auth/auth_desk_widgets.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/theme/app_palette.dart';
import 'package:ama_legal_solutions/utils/global_notifiers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

enum _ProfileRoleKind { leadUser, client, advocate, legalExpert, admin, guest }

/// Unified Elevated Card Desk profile screen matching the Register Account
/// form system ([AuthDeskCard], [AuthDeskTextField], [AuthDeskDropdownField],
/// [AuthDeskPrimaryButton]) across Espresso Refined (light) and Night Desk
/// (dark) themes.
///
/// Renders role-tailored fields:
/// - `user` (Lead): Profile Photo + editable Name/Email/State + verified Phone
/// - `client`: Profile Photo + read-only Personal, KYC & Legal Representation
/// - `advocate` / `legal_expert` / `admin`: Profile Photo + Staff Details
/// - `guest`: Sign-in prompt fallback
class MyProfileScreen extends StatefulWidget {
  final String userRole;

  const MyProfileScreen({super.key, required this.userRole});

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _emailController = TextEditingController();
  final TextEditingController _phoneDisplayController = TextEditingController();
  final ValueNotifier<String?> _selectedState = ValueNotifier<String?>(null);

  late final List<String> _baseStates;
  bool _isEditing = false;
  bool _isLoadingStaff = false;
  bool _syncScheduled = false;
  String _rawPhone = '';
  String _staffName = '';
  String _staffEmail = '';
  String _staffPhone = '';
  String? _nameError;
  String? _emailError;
  String? _stateError;

  String _effectiveRoleString(BuildContext context, {bool listen = false}) {
    final live = listen
        ? context.watch<RealTimeRoleProvider>().role?.trim()
        : context.read<RealTimeRoleProvider>().role?.trim();
    if (live != null && live.isNotEmpty) return live;
    return widget.userRole.trim();
  }

  _ProfileRoleKind _roleKindFor(String role) {
    switch (role.trim().toLowerCase()) {
      case 'user':
      case 'users':
        return _ProfileRoleKind.leadUser;
      case 'client':
        return _ProfileRoleKind.client;
      case 'advocate':
        return _ProfileRoleKind.advocate;
      case 'legal_expert':
        return _ProfileRoleKind.legalExpert;
      case 'admin':
        return _ProfileRoleKind.admin;
      default:
        return _ProfileRoleKind.guest;
    }
  }

  _ProfileRoleKind get _roleKind =>
      _roleKindFor(_effectiveRoleString(context, listen: false));

  bool get _isLeadUser => _roleKind == _ProfileRoleKind.leadUser;
  bool get _isClient => _roleKind == _ProfileRoleKind.client;
  bool get _isStaff =>
      _roleKind == _ProfileRoleKind.advocate ||
      _roleKind == _ProfileRoleKind.legalExpert ||
      _roleKind == _ProfileRoleKind.admin;

  String get _roleDisplayLabel {
    switch (_roleKind) {
      case _ProfileRoleKind.advocate:
        return 'Advocate';
      case _ProfileRoleKind.legalExpert:
        return 'Legal Expert';
      case _ProfileRoleKind.admin:
        return 'Admin';
      case _ProfileRoleKind.client:
        return 'Client';
      case _ProfileRoleKind.leadUser:
        return 'User';
      case _ProfileRoleKind.guest:
        return 'Guest';
    }
  }

  @override
  void initState() {
    super.initState();
    _baseStates = FormData.indianStates.toSet().toList();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final provider = Provider.of<UserInfoProvider>(context, listen: false);
      if (_isLeadUser) {
        await provider.getLeadByPhone(context);
        if (!mounted) return;
        _syncControllersFromProvider(provider);
        setState(() {});
      } else if (_isClient) {
        await provider.fetchUserInfo(context, false);
        if (!mounted) return;
        _syncControllersFromProvider(provider);
        setState(() {});
      } else if (_isStaff) {
        setState(() => _isLoadingStaff = true);
        final storedName = (await getUserName())?.trim() ?? '';
        final storedEmail = (await getUserEmail())?.trim() ?? '';
        final storedPhone = (await getUserPhone())?.trim() ?? '';
        if (!mounted) return;
        setState(() {
          _staffName = storedName.isNotEmpty
              ? storedName
              : (globalUserName.value?.trim() ?? '');
          _staffEmail = storedEmail.isNotEmpty
              ? storedEmail
              : (globalEmail.value?.trim() ?? '');
          _staffPhone = storedPhone;
          _rawPhone = storedPhone;
          _isLoadingStaff = false;
        });
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneDisplayController.dispose();
    _selectedState.dispose();
    super.dispose();
  }

  String _formatPhoneForDisplay(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 12 && digits.startsWith('91')) {
      return digits.substring(2);
    }
    if (digits.length == 11 && digits.startsWith('0')) {
      return digits.substring(1);
    }
    return trimmed;
  }

  bool _shouldShowCountryChip(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    return digits.length == 10 ||
        (digits.length == 12 && digits.startsWith('91'));
  }

  String _maskAadhar(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';
    final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length == 12) {
      return 'XXXX XXXX ${digits.substring(8)}';
    }
    if (digits.length >= 8) {
      return '${'X' * (digits.length - 4)}${digits.substring(digits.length - 4)}';
    }
    return trimmed;
  }

  String _maskPan(String raw) {
    final trimmed = raw.trim().toUpperCase();
    if (trimmed.isEmpty) return '';
    if (trimmed.length <= 4) return 'XXXX';
    return '${'X' * (trimmed.length - 4)}${trimmed.substring(trimmed.length - 4)}';
  }

  Future<void> _retryFetch(UserInfoProvider provider) async {
    if (_isLeadUser) {
      await provider.getLeadByPhone(context);
      if (!mounted) return;
      _syncControllersFromProvider(provider);
      setState(() {});
    } else if (_isClient) {
      await provider.fetchUserInfo(context, false);
      if (!mounted) return;
      _syncControllersFromProvider(provider);
      setState(() {});
    }
  }

  bool _needsControllerSync(UserInfoProvider provider) {
    if (_isLeadUser && provider.leadsInfo?.data != null) {
      final d = provider.leadsInfo!.data!;
      final nextName = d.name ?? '';
      final nextEmail = d.email ?? '';
      final nextRawPhone = d.phone ?? '';
      final nextDisplayPhone = _formatPhoneForDisplay(nextRawPhone);
      final nextState = (d.state ?? '').trim();
      final normalizedState = nextState.isEmpty ? null : nextState;

      return _nameController.text != nextName ||
          _emailController.text != nextEmail ||
          _rawPhone != nextRawPhone ||
          _phoneDisplayController.text != nextDisplayPhone ||
          _selectedState.value != normalizedState;
    } else if (_isClient && provider.userInfo != null) {
      final u = provider.userInfo!;
      final nextDisplayPhone = _formatPhoneForDisplay(u.phone);
      return _nameController.text != u.name ||
          _emailController.text != u.email ||
          _rawPhone != u.phone ||
          _phoneDisplayController.text != nextDisplayPhone;
    }
    return false;
  }

  void _scheduleControllerSync() {
    if (_syncScheduled) return;
    _syncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _syncScheduled = false;
      if (!mounted || _isEditing) return;
      final provider = Provider.of<UserInfoProvider>(context, listen: false);
      if (_needsControllerSync(provider)) {
        _syncControllersFromProvider(provider);
      }
    });
  }

  void _syncControllersFromProvider(UserInfoProvider provider) {
    if (_isLeadUser && provider.leadsInfo?.data != null) {
      final d = provider.leadsInfo!.data!;
      final nextName = d.name ?? '';
      final nextEmail = d.email ?? '';
      final nextRawPhone = d.phone ?? '';
      final nextDisplayPhone = _formatPhoneForDisplay(nextRawPhone);
      final nextState = (d.state ?? '').trim();

      if (_nameController.text != nextName) _nameController.text = nextName;
      if (_emailController.text != nextEmail) _emailController.text = nextEmail;
      _rawPhone = nextRawPhone;
      if (_phoneDisplayController.text != nextDisplayPhone) {
        _phoneDisplayController.text = nextDisplayPhone;
      }
      final normalizedState = nextState.isEmpty ? null : nextState;
      if (_selectedState.value != normalizedState) {
        _selectedState.value = normalizedState;
      }
    } else if (_isClient && provider.userInfo != null) {
      final u = provider.userInfo!;
      if (_nameController.text != u.name) _nameController.text = u.name;
      if (_emailController.text != u.email) _emailController.text = u.email;
      _rawPhone = u.phone;
      final nextDisplayPhone = _formatPhoneForDisplay(u.phone);
      if (_phoneDisplayController.text != nextDisplayPhone) {
        _phoneDisplayController.text = nextDisplayPhone;
      }
    }
  }

  List<String> _availableStates() {
    final current = _selectedState.value?.trim();
    if (current == null || current.isEmpty || _baseStates.contains(current)) {
      return _baseStates;
    }
    return [current, ..._baseStates];
  }

  bool _validateForm() {
    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final state = (_selectedState.value ?? '').trim();

    String? nameErr;
    String? emailErr;
    String? stateErr;

    if (name.isEmpty) {
      nameErr = 'Please enter your full name';
    }
    if (email.isEmpty) {
      emailErr = 'Please enter your email address';
    } else if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      emailErr = 'Please enter a valid email address';
    }
    if (state.isEmpty) {
      stateErr = 'Please select your state';
    }

    setState(() {
      _nameError = nameErr;
      _emailError = emailErr;
      _stateError = stateErr;
    });

    return nameErr == null && emailErr == null && stateErr == null;
  }

  void _enterEditMode(UserInfoProvider provider) {
    _syncControllersFromProvider(provider);
    setState(() {
      _isEditing = true;
      _nameError = null;
      _emailError = null;
      _stateError = null;
    });
  }

  void _cancelEditMode(UserInfoProvider provider) {
    FocusManager.instance.primaryFocus?.unfocus();
    _syncControllersFromProvider(provider);
    setState(() {
      _isEditing = false;
      _nameError = null;
      _emailError = null;
      _stateError = null;
    });
  }

  Future<void> _onUpdatePressed(UserInfoProvider provider) async {
    if (provider.isUpdating) return;
    FocusManager.instance.primaryFocus?.unfocus();

    if (!_validateForm()) return;

    final phone = _rawPhone.trim();
    if (phone.isEmpty) {
      showCustomMessage(
        context,
        'Unable to verify your phone number. Please refresh and try again.',
        true,
      );
      return;
    }

    final name = _nameController.text.trim();
    final email = _emailController.text.trim();
    final state = (_selectedState.value ?? '').trim();

    final response = await provider.updateUserData(
      context,
      phone: phone,
      name: name.isEmpty ? null : name,
      email: email.isEmpty ? null : email,
      state: _isLeadUser ? (state.isEmpty ? null : state) : null,
    );

    if (!mounted) return;
    if (response.success) {
      setState(() => _isEditing = false);
      await provider.getLeadByPhone(context);
      if (!mounted) return;
      _syncControllersFromProvider(provider);
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool isDark = context.watch<ThemeProvider>().isDarkMode;
    // Subscribe to live role changes so profile updates if role changes mid-session.
    _effectiveRoleString(context, listen: true);
    final AuthDeskStyle s = AuthDeskStyle(isDark);
    final AppPalette p = s.p;

    final overlayStyle = isDark
        ? const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.light,
            statusBarBrightness: Brightness.dark,
          )
        : const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          );

    return Consumer<UserInfoProvider>(
      builder: (context, provider, _) {
        final bool isLoading = _isLeadUser
            ? provider.isFetching
            : _isClient
            ? provider.isLoading
            : _isLoadingStaff;

        if (!_isEditing &&
            (_isLeadUser || _isClient) &&
            _needsControllerSync(provider)) {
          _scheduleControllerSync();
        }

        return PopScope(
          canPop: !_isEditing && !provider.isUpdating,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop && _isEditing && !provider.isUpdating) {
              _cancelEditMode(provider);
            }
          },
          child: AnnotatedRegion<SystemUiOverlayStyle>(
            value: overlayStyle,
            child: Scaffold(
              backgroundColor: p.canvas,
              appBar: AppBar(
                elevation: 0,
                scrolledUnderElevation: 0,
                backgroundColor: p.canvas,
                surfaceTintColor: Colors.transparent,
                automaticallyImplyLeading: false,
                systemOverlayStyle: overlayStyle,
                shape: Border(
                  bottom: BorderSide(color: p.headerBorder, width: 1),
                ),
                titleSpacing: 0,
                title: Padding(
                  padding: const EdgeInsets.only(left: 4, right: 8),
                  child: Row(
                    children: [
                      IconButton(
                        tooltip: 'Back',
                        onPressed: provider.isUpdating
                            ? null
                            : () {
                                if (_isEditing) {
                                  _cancelEditMode(provider);
                                  return;
                                }
                                AppNavigation.goBack(context);
                              },
                        icon: Image.asset(
                          AppAssets.backArrowIcon,
                          width: 22,
                          height: 22,
                          fit: BoxFit.contain,
                          color: p.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Text(
                        'My Profile',
                        style: GoogleFonts.outfit(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: p.textPrimary,
                        ),
                      ),
                      const Spacer(),
                      if (_isLeadUser && !isLoading)
                        TextButton.icon(
                          onPressed: provider.isUpdating
                              ? null
                              : () => _isEditing
                                    ? _cancelEditMode(provider)
                                    : _enterEditMode(provider),
                          style: TextButton.styleFrom(
                            foregroundColor: _isEditing
                                ? p.textSecondary
                                : p.accent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            minimumSize: const Size(48, 38),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: Icon(
                            _isEditing
                                ? Icons.close_rounded
                                : Icons.edit_outlined,
                            size: 17,
                          ),
                          label: Text(
                            _isEditing ? 'Cancel' : 'Edit',
                            style: GoogleFonts.outfit(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              body: Stack(
                children: [
                  SafeArea(
                    top: false,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                      child: Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 440),
                          child: _buildRoleBody(
                            context,
                            isDark: isDark,
                            s: s,
                            p: p,
                            provider: provider,
                            isLoading: isLoading,
                          ),
                        ),
                      ),
                    ),
                  ),
                  if (provider.isUpdating)
                    Positioned.fill(
                      child: AbsorbPointer(
                        absorbing: true,
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.35),
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 24,
                                vertical: 20,
                              ),
                              decoration: s.cardDecoration,
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  SizedBox(
                                    width: 26,
                                    height: 26,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: p.goldHighlight,
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  Text(
                                    'Saving changes...',
                                    style: GoogleFonts.outfit(
                                      fontSize: 14.5,
                                      fontWeight: FontWeight.w600,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildRoleBody(
    BuildContext context, {
    required bool isDark,
    required AuthDeskStyle s,
    required AppPalette p,
    required UserInfoProvider provider,
    required bool isLoading,
  }) {
    if (_isLeadUser) {
      return _buildLeadProfileCard(
        context,
        isDark: isDark,
        s: s,
        p: p,
        provider: provider,
        isLoading: isLoading,
      );
    }
    if (_isClient) {
      return _buildClientProfileCard(
        context,
        isDark: isDark,
        s: s,
        p: p,
        provider: provider,
        isLoading: isLoading,
      );
    }
    if (_isStaff) {
      return _buildStaffProfileCard(
        context,
        isDark: isDark,
        s: s,
        p: p,
        isLoading: isLoading,
      );
    }
    return _buildGuestFallbackCard(context, isDark: isDark, s: s, p: p);
  }

  /// 1. USER (Lead): Editable Full Name, Email ID, State + Verified Phone
  Widget _buildLeadProfileCard(
    BuildContext context, {
    required bool isDark,
    required AuthDeskStyle s,
    required AppPalette p,
    required UserInfoProvider provider,
    required bool isLoading,
  }) {
    final lead = provider.leadsInfo?.data;
    final states = _availableStates();

    return AuthDeskCard(
      isDark: isDark,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _isEditing ? 'Edit Your Profile' : 'Personal Information',
                      style: GoogleFonts.outfit(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.2,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      _isEditing
                          ? 'Update your details below and tap save.'
                          : 'Keep your contact details up to date.',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: p.textSecondary,
                        height: 1.38,
                      ),
                    ),
                  ],
                ),
              ),
              if (_isEditing) ...[
                const SizedBox(width: 8),
                AuthDeskPillBadge(
                  isDark: isDark,
                  label: 'Editing',
                  icon: Icons.edit_outlined,
                ),
              ],
            ],
          ),

          const SizedBox(height: 16),
          Divider(color: s.hairline, height: 1, thickness: 1),
          const SizedBox(height: 16),

          AuthDeskSectionEyebrow(isDark: isDark, title: 'Your Details'),
          const SizedBox(height: 12),

          if (isLoading) ...[
            _buildFieldShimmer(p, 'Full Name'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Email ID'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Phone Number'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'State'),
          ] else if (lead == null &&
              provider.errorMessage != null &&
              !_isEditing) ...[
            _buildFetchErrorBanner(p, provider.errorMessage!, () {
              _retryFetch(provider);
            }),
          ] else if (_isEditing) ...[
            AuthDeskTextField(
              isDark: isDark,
              label: 'Full Name',
              hintText: 'Enter your full name',
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              errorText: _nameError,
              onChanged: (_) {
                if (_nameError != null) setState(() => _nameError = null);
              },
            ),
            const SizedBox(height: 13),

            AuthDeskTextField(
              isDark: isDark,
              label: 'Email ID',
              hintText: 'name@example.com',
              controller: _emailController,
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              errorText: _emailError,
              onChanged: (_) {
                if (_emailError != null) setState(() => _emailError = null);
              },
            ),
            const SizedBox(height: 13),

            AuthDeskTextField(
              isDark: isDark,
              label: 'Phone Number',
              optionalTag: 'Verified',
              hintText: '10-digit mobile number',
              controller: _phoneDisplayController,
              enabled: false,
              leading: _shouldShowCountryChip(_rawPhone)
                  ? AuthCountryCodeChip(isDark: isDark)
                  : null,
              trailing: Icon(
                Icons.lock_outline_rounded,
                size: 16,
                color: p.textMuted,
              ),
            ),
            const SizedBox(height: 13),

            AuthDeskDropdownField(
              isDark: isDark,
              label: 'State',
              hintText: 'Select your State',
              items: states,
              valueListenable: _selectedState,
              errorText: _stateError,
              onChanged: (newValue) {
                _selectedState.value = newValue;
                if (_stateError != null) setState(() => _stateError = null);
              },
            ),

            const SizedBox(height: 22),

            Row(
              children: [
                Expanded(
                  child: _buildSecondaryButton(
                    p: p,
                    label: 'Cancel',
                    onPressed: provider.isUpdating
                        ? null
                        : () => _cancelEditMode(provider),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: AuthDeskPrimaryButton(
                    isDark: isDark,
                    label: 'Save Changes',
                    isLoading: provider.isUpdating,
                    onPressed: () => _onUpdatePressed(provider),
                  ),
                ),
              ],
            ),
          ] else ...[
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Full Name',
              value: lead?.name ?? _nameController.text,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Email ID',
              value: lead?.email ?? _emailController.text,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Phone Number',
              optionalTag: 'Verified',
              value: _formatPhoneForDisplay(lead?.phone ?? _rawPhone),
              leading: _shouldShowCountryChip(lead?.phone ?? _rawPhone)
                  ? AuthCountryCodeChip(isDark: isDark)
                  : null,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'State',
              value: lead?.state ?? (_selectedState.value ?? ''),
            ),
          ],
        ],
      ),
    );
  }

  /// 2. CLIENT (Enrolled): Profile Photo + Read-only Personal, KYC (masked Aadhar), Advocates
  Widget _buildClientProfileCard(
    BuildContext context, {
    required bool isDark,
    required AuthDeskStyle s,
    required AppPalette p,
    required UserInfoProvider provider,
    required bool isLoading,
  }) {
    final user = provider.userInfo;
    final secondaryAdv = (user?.allocAdvSecondary ?? '').trim();

    return AuthDeskCard(
      isDark: isDark,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Personal Information',
            style: GoogleFonts.outfit(
              fontSize: 21,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
              height: 1.2,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            'Your verified client & case details on record.',
            style: GoogleFonts.outfit(
              fontSize: 13,
              fontWeight: FontWeight.w400,
              color: p.textSecondary,
              height: 1.38,
            ),
          ),

          const SizedBox(height: 16),
          Divider(color: s.hairline, height: 1, thickness: 1),
          const SizedBox(height: 16),

          AuthDeskSectionEyebrow(isDark: isDark, title: 'Your Details'),
          const SizedBox(height: 12),

          if (isLoading) ...[
            _buildFieldShimmer(p, 'Full Name'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Phone Number'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Email ID'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'City'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Date of Birth'),
          ] else if (user == null && provider.errorMessage != null) ...[
            _buildFetchErrorBanner(p, provider.errorMessage!, () {
              _retryFetch(provider);
            }),
          ] else ...[
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Full Name',
              value: user?.name ?? '',
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Phone Number',
              optionalTag: 'Verified',
              value: _formatPhoneForDisplay(user?.phone ?? ''),
              leading: _shouldShowCountryChip(user?.phone ?? '')
                  ? AuthCountryCodeChip(isDark: isDark)
                  : null,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Email ID',
              value: user?.email ?? '',
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'City',
              value: user?.city ?? '',
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Date of Birth',
              value: user?.dob ?? '',
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Occupation',
              value: user?.occupation ?? '',
            ),

            const SizedBox(height: 18),
            Divider(color: s.hairline, height: 1, thickness: 1),
            const SizedBox(height: 16),

            AuthDeskSectionEyebrow(isDark: isDark, title: 'Identity & KYC'),
            const SizedBox(height: 12),

            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Aadhar Number',
              value: _maskAadhar(user?.aadharNumber ?? ''),
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'PAN Card Number',
              value: _maskPan(user?.panNumber ?? ''),
            ),

            const SizedBox(height: 18),
            Divider(color: s.hairline, height: 1, thickness: 1),
            const SizedBox(height: 16),

            AuthDeskSectionEyebrow(
              isDark: isDark,
              title: 'Legal Representation',
            ),
            const SizedBox(height: 12),

            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Assigned Advocate',
              value: user?.allocAdv ?? '',
            ),
            if (secondaryAdv.isNotEmpty) ...[
              const SizedBox(height: 13),
              _buildReadOnlyField(
                isDark: isDark,
                s: s,
                p: p,
                label: 'Secondary Advocate',
                value: secondaryAdv,
              ),
            ],
          ],
        ],
      ),
    );
  }

  /// 3. STAFF (`advocate`, `legal_expert`, `admin`): Profile Photo + Name, Email, Verified Phone, Role
  Widget _buildStaffProfileCard(
    BuildContext context, {
    required bool isDark,
    required AuthDeskStyle s,
    required AppPalette p,
    required bool isLoading,
  }) {
    final roleBadgeIcon = _roleKind == _ProfileRoleKind.advocate
        ? Icons.gavel_outlined
        : _roleKind == _ProfileRoleKind.legalExpert
        ? Icons.forum_outlined
        : Icons.admin_panel_settings_outlined;

    return AuthDeskCard(
      isDark: isDark,
      padding: const EdgeInsets.fromLTRB(18, 20, 18, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Personal Information',
                      style: GoogleFonts.outfit(
                        fontSize: 21,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                        height: 1.2,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      'Your AMA Legal Solutions staff profile details.',
                      style: GoogleFonts.outfit(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: p.textSecondary,
                        height: 1.38,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              AuthDeskPillBadge(
                isDark: isDark,
                label: _roleDisplayLabel,
                icon: roleBadgeIcon,
              ),
            ],
          ),

          const SizedBox(height: 16),
          Divider(color: s.hairline, height: 1, thickness: 1),
          const SizedBox(height: 16),

          AuthDeskSectionEyebrow(isDark: isDark, title: 'Your Details'),
          const SizedBox(height: 12),

          if (isLoading) ...[
            _buildFieldShimmer(p, 'Full Name'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Email ID'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Phone Number'),
            const SizedBox(height: 13),
            _buildFieldShimmer(p, 'Role'),
          ] else ...[
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Full Name',
              value: _staffName,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Email ID',
              value: _staffEmail,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Phone Number',
              optionalTag: 'Verified',
              value: _formatPhoneForDisplay(_staffPhone),
              leading: _shouldShowCountryChip(_staffPhone)
                  ? AuthCountryCodeChip(isDark: isDark)
                  : null,
            ),
            const SizedBox(height: 13),
            _buildReadOnlyField(
              isDark: isDark,
              s: s,
              p: p,
              label: 'Role',
              value: _roleDisplayLabel,
            ),
          ],
        ],
      ),
    );
  }

  /// 4. GUEST defensive fallback (normally blocked by LoginRequiredDialog on Account screen)
  Widget _buildGuestFallbackCard(
    BuildContext context, {
    required bool isDark,
    required AuthDeskStyle s,
    required AppPalette p,
  }) {
    return AuthDeskCard(
      isDark: isDark,
      padding: const EdgeInsets.fromLTRB(20, 26, 20, 24),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(color: p.pillBg, shape: BoxShape.circle),
            child: Icon(Icons.lock_outline_rounded, size: 26, color: p.accent),
          ),
          const SizedBox(height: 14),
          Text(
            'Sign in to view your profile',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 19,
              fontWeight: FontWeight.w600,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Create an account or log in to manage your personal details and profile picture.',
            textAlign: TextAlign.center,
            style: GoogleFonts.outfit(
              fontSize: 13.5,
              color: p.textSecondary,
              height: 1.4,
            ),
          ),
          const SizedBox(height: 20),
          AuthDeskPrimaryButton(
            isDark: isDark,
            label: 'Sign In',
            onPressed: () => context.pushNamed(AppScreenNames.logIn),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyField({
    required bool isDark,
    required AuthDeskStyle s,
    required AppPalette p,
    required String label,
    required String value,
    String? optionalTag,
    Widget? leading,
  }) {
    final cleaned = value.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                label,
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                  color: p.textSecondary,
                  height: 1.2,
                ),
              ),
            ),
            if (optionalTag != null)
              Text(
                optionalTag,
                style: GoogleFonts.outfit(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w500,
                  color: p.accent,
                  height: 1.2,
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          constraints: const BoxConstraints(minHeight: 46),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: s.fieldFill,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.border, width: 1),
          ),
          child: Row(
            children: [
              if (leading != null) ...[leading, const SizedBox(width: 9)],
              Expanded(
                child: Text(
                  cleaned.isNotEmpty ? cleaned : '—',
                  style: GoogleFonts.outfit(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w500,
                    color: cleaned.isNotEmpty ? p.textPrimary : p.textMuted,
                    height: 1.25,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFetchErrorBanner(
    AppPalette p,
    String message,
    VoidCallback onRetry,
  ) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: p.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            message,
            style: GoogleFonts.outfit(fontSize: 13.5, color: p.textSecondary),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: onRetry,
            style: TextButton.styleFrom(
              foregroundColor: p.accent,
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            icon: const Icon(Icons.refresh_rounded, size: 16),
            label: Text(
              'Retry',
              style: GoogleFonts.outfit(
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldShimmer(AppPalette p, String label) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.outfit(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: p.textSecondary,
            height: 1.2,
          ),
        ),
        const SizedBox(height: 6),
        Shimmer.fromColors(
          baseColor: p.shimmerBase,
          highlightColor: p.shimmerHighlight,
          child: Container(
            width: double.infinity,
            height: 46,
            decoration: BoxDecoration(
              color: p.shimmerBase,
              borderRadius: BorderRadius.circular(12),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSecondaryButton({
    required AppPalette p,
    required String label,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      height: 48,
      child: Material(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onPressed,
          child: Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: p.border),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: GoogleFonts.outfit(
                fontSize: 14.5,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
