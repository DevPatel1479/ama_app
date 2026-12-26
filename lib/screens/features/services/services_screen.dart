import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/custom_widgets/bottom_navigation.dart';
import 'package:ama_legal_solutions/custom_widgets/login_required_dialog.dart';
import 'package:ama_legal_solutions/custom_widgets/quick_contact_button.dart'
    show bottomNavClearance;
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/services_model.dart';
import 'package:ama_legal_solutions/provider/client/check_service_type_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/services/service_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:ama_legal_solutions/routes/app_paths_screen.dart';
import 'package:ama_legal_solutions/routes/app_screen_names.dart';
import 'package:ama_legal_solutions/screens/features/services/services_catalog_meta.dart';
import 'package:ama_legal_solutions/screens/roles/user/data_fetch_methods/user_data_fetch.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:ama_legal_solutions/utils/contact_launcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';
import 'package:shimmer/shimmer.dart';

const String _descriptionHint = 'Describe your query (required)...';
const String _descriptionRequiredError =
    'Please describe your query before sending.';

/// Unified Services & Quick Help screen for Guest, User (Lead), and Client roles.
/// Supports both Night Desk (dark) and Espresso Refined (light) themes via
/// [HomePalette] and operates 100% on existing backend endpoints with zero DB changes.
class ServicesScreen extends StatefulWidget {
  const ServicesScreen({super.key});

  @override
  State<ServicesScreen> createState() => _ServicesScreenState();
}

class _ServicesScreenState extends State<ServicesScreen> {
  static const List<String> _urgencyOptions = [
    'Today (Urgent)',
    'This Week',
    'Flexible',
  ];

  static const String _otherServiceTitle = 'Other Services';
  static final ServiceModel _otherServiceItem = ServiceModel(
    id: '__other_services__',
    title: _otherServiceTitle,
    preview: 'Any other legal matter or custom enquiry',
    description: '',
    order: 9999,
    isActive: true,
  );

  int _wizardStep = 1;
  String? _selectedServiceTitle;
  String? _otherPickedServiceTitle;
  String _selectedUrgency = _urgencyOptions.first;

  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _guestNameController = TextEditingController();
  final TextEditingController _guestPhoneController = TextEditingController();

  String _savedName = '';
  String _savedPhone = '';
  bool _checkedClientServiceType = false;
  bool _isSubmittingHero = false;
  String? _noteError;

  @override
  void initState() {
    super.initState();
    _loadSavedContact();
  }

  @override
  void dispose() {
    _noteController.dispose();
    _guestNameController.dispose();
    _guestPhoneController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedContact() async {
    final name = (await getUserName())?.trim() ?? '';
    final phone = (await getUserPhone())?.trim() ?? '';
    if (!mounted) return;
    setState(() {
      _savedName = name;
      _savedPhone = phone;
    });
    _maybeCheckClientServiceType(phone);
  }

  void _maybeCheckClientServiceType(String phone) {
    if (_checkedClientServiceType || phone.isEmpty || !mounted) return;
    final role = context.read<RealTimeRoleProvider>().role?.toLowerCase();
    if (role != 'client') return;
    final prov = context.read<CheckServiceTypeProvider>();
    if (prov.response != null || prov.isLoading) {
      _checkedClientServiceType = true;
      return;
    }
    _checkedClientServiceType = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<CheckServiceTypeProvider>().checkServiceType(
        context,
        phone,
        silent: true,
      );
    });
  }

  bool _isGuestRole(String? role) {
    final r = role?.trim().toLowerCase() ?? '';
    return r.isEmpty || r == 'guest';
  }

  bool _isClientRole(String? role) =>
      (role?.trim().toLowerCase() ?? '') == 'client';

  /// Places "Loan Settlement" first while keeping the remaining services in
  /// their original Firestore order (purely client-side, zero DB edits).
  List<ServiceModel> _prioritizeServices(List<ServiceModel> raw) {
    if (raw.length <= 1) return raw;
    final idx = raw.indexWhere((s) {
      final t = s.title.trim().toLowerCase();
      return t.contains('loan') && t.contains('settlement');
    });
    if (idx <= 0) return raw;
    return [raw[idx], ...raw.sublist(0, idx), ...raw.sublist(idx + 1)];
  }

  String _formatPhoneDisplay(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.isEmpty) return '';
    final ten = digits.length > 10
        ? digits.substring(digits.length - 10)
        : digits;
    if (ten.length == 10) {
      return '+91 ${ten.substring(0, 5)} ${ten.substring(5)}';
    }
    return '+91 $ten';
  }

  String _buildStructuredQuery({
    required String urgency,
    String? subIssue,
    required String note,
    required bool isClientCrossSell,
  }) {
    final urgencyTag = '[${urgency.trim().toUpperCase()}]';
    final extraTags = <String>[
      if (subIssue != null && subIssue.trim().isNotEmpty)
        '[${subIssue.trim()}]',
      if (isClientCrossSell) '[Priority Existing Client]',
    ];
    final cleanNote = note.trim();
    final parts = <String>[
      urgencyTag,
      ...extraTags,
      if (cleanNote.isNotEmpty) cleanNote,
    ];
    return parts.join(' ');
  }

  Future<void> _saveGuestRedirect(String serviceTitle) async {
    final redirect = Uri(
      path: AppPathsForScreen.raiseQueryPath,
      queryParameters: {'isFilingDispute': 'true', 'service': serviceTitle},
    ).toString();
    await LocalStorageHelper.saveString(
      kPostAuthRedirectKey,
      '$redirect|${DateTime.now().millisecondsSinceEpoch}',
    );
  }

  void _showGuestAuthDialog(
    BuildContext hostContext, {
    required String serviceTitle,
  }) {
    if (!hostContext.mounted) return;
    final isDark = hostContext.read<ThemeProvider>().isDarkMode;
    final router = GoRouter.of(hostContext);
    final redirect = Uri(
      path: AppPathsForScreen.raiseQueryPath,
      queryParameters: {'isFilingDispute': 'true', 'service': serviceTitle},
    ).toString();
    showDialog(
      context: hostContext,
      builder: (dialogContext) => LoginRequiredDialog(
        isDarkTheme: isDark,
        title: 'Sign in to continue',
        message:
            'Sign in or create a free account so our legal experts can help you with $serviceTitle.',
        redirectPath: redirect,
        onLoginPressed: () {
          if (dialogContext.mounted && Navigator.of(dialogContext).canPop()) {
            Navigator.of(dialogContext).pop();
          }
          router.pushNamed(AppScreenNames.logIn);
        },
      ),
    );
  }

  Future<bool> _handleSubmit({
    required BuildContext hostContext,
    required String serviceTitle,
    required String urgency,
    String? subIssue,
    required String note,
    required bool isGuest,
    required bool isClient,
    required bool isClientActiveService,
    String guestName = '',
    String guestPhone = '',
    bool showGuestDialog = true,
  }) async {
    FocusManager.instance.primaryFocus?.unfocus();

    // 1. GUEST -> Save any typed prefill and open LoginRequiredDialog popup
    if (isGuest) {
      final cleanPhone = guestPhone.replaceAll(RegExp(r'[^0-9]'), '');
      if (cleanPhone.isNotEmpty && cleanPhone.length != 10) {
        showCustomMessage(
          hostContext,
          'Please enter a valid 10-digit mobile number or leave it blank to continue.',
          true,
        );
        return false;
      }

      final structuredConcern =
          '[$serviceTitle] ${_buildStructuredQuery(urgency: urgency, subIssue: subIssue, note: note, isClientCrossSell: false)}';

      await PendingSignupPrefill.save(
        name: guestName,
        phone: cleanPhone,
        query: structuredConcern,
      );
      await _saveGuestRedirect(serviceTitle);

      if (!hostContext.mounted) return false;
      if (showGuestDialog) {
        _showGuestAuthDialog(hostContext, serviceTitle: serviceTitle);
      }
      return true;
    }

    // 2. REGISTERED USER OR CLIENT -> Submit via existing QueryProvider endpoints
    final queryProvider = hostContext.read<QueryProvider>();
    if (queryProvider.isLoading || queryProvider.isFileDisputeLoading) {
      return false;
    }

    final actualRole = hostContext.read<RealTimeRoleProvider>().actualRole;
    final role = (actualRole ?? await getUserRole() ?? 'user').trim();
    final phone =
        (_savedPhone.isNotEmpty ? _savedPhone : (await getUserPhone() ?? ''))
            .trim();
    final name =
        (_savedName.isNotEmpty ? _savedName : (await getUserName() ?? 'Client'))
            .trim();

    if (phone.isEmpty) {
      if (!hostContext.mounted) return false;
      showCustomMessage(
        hostContext,
        'Could not find your registered phone number. Please log in again.',
        true,
      );
      return false;
    }

    final structuredQuery = _buildStructuredQuery(
      urgency: urgency,
      subIssue: subIssue,
      note: note,
      isClientCrossSell: isClient && !isClientActiveService,
    );

    if (!hostContext.mounted) return false;

    // Active enrolled service for a real Client -> route directly to assigned advocate
    final bool routeToAssignedAdvocate = isClient && isClientActiveService;

    final bool ok = await queryProvider.raiseQuery(
      context: hostContext,
      role: role.isEmpty ? 'user' : role,
      phone: phone,
      name: name.isEmpty ? 'Client' : name,
      queryText: routeToAssignedAdvocate ? note.trim() : structuredQuery,
      fileDispute: !routeToAssignedAdvocate,
      selectedService: serviceTitle,
      customSuccessMessage: routeToAssignedAdvocate
          ? 'Sent to your assigned advocate! Check Casedesk for live updates.'
          : isClient
          ? 'Priority client request received! Our legal team will call you shortly.'
          : 'Consultation request received! A legal expert will call you shortly.',
    );

    return ok;
  }

  Future<void> _openServiceDetailSheet(
    BuildContext context, {
    required ServiceModel service,
    required HomePalette palette,
    required bool isGuest,
    required bool isClient,
    required bool isClientActiveService,
  }) async {
    final result = await showModalBottomSheet<_ServiceSheetResult>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => _ServiceDetailSheet(
        service: service,
        palette: palette,
        isGuest: isGuest,
        isClient: isClient,
        isClientActiveService: isClientActiveService,
        savedPhoneDisplay: _savedPhone.isNotEmpty
            ? _formatPhoneDisplay(_savedPhone)
            : '',
        initialGuestName: _guestNameController.text,
        initialGuestPhone: _guestPhoneController.text,
        urgencyOptions: _urgencyOptions,
        onSubmit:
            ({
              required String urgency,
              required String note,
              required String guestName,
              required String guestPhone,
            }) => _handleSubmit(
              hostContext: this.context,
              serviceTitle: service.title,
              urgency: urgency,
              note: note,
              isGuest: isGuest,
              isClient: isClient,
              isClientActiveService: isClientActiveService,
              guestName: guestName,
              guestPhone: guestPhone,
              showGuestDialog: false,
            ),
      ),
    );

    if (!mounted) return;
    if (result == _ServiceSheetResult.openLoginDialog) {
      _showGuestAuthDialog(this.context, serviceTitle: service.title);
    } else if (result == _ServiceSheetResult.openCasedesk) {
      AppNavigation.openTab(
        this.context,
        AppPathsForScreen.overviewCaseDeskPath,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final p = HomePalette(isDark);
    final role = context.watch<RealTimeRoleProvider>().role?.toLowerCase();
    final isGuest = _isGuestRole(role);
    final isClient = _isClientRole(role);

    if (isClient && _savedPhone.isNotEmpty && !_checkedClientServiceType) {
      _maybeCheckClientServiceType(_savedPhone);
    }

    final checkServiceProv = context.watch<CheckServiceTypeProvider>();
    final String? clientActiveServiceType =
        (isClient && (checkServiceProv.response?.success ?? false))
        ? checkServiceProv.response?.serviceType
        : null;

    final servicesProvider = context.watch<ServicesProvider>();
    final services = _prioritizeServices(servicesProvider.services);
    final isLoading = servicesProvider.loading;

    // Ensure selected service stays valid once live Firestore services arrive.
    String effectiveSelectedService = _selectedServiceTitle ?? '';
    if (services.isNotEmpty) {
      final exists =
          effectiveSelectedService == _otherServiceTitle ||
          services.any((s) => s.title == effectiveSelectedService);
      if (!exists) {
        effectiveSelectedService = services.first.title;
      }
    } else if (effectiveSelectedService.isEmpty) {
      effectiveSelectedService = 'Loan Settlement';
    }

    final bool selectedIsClientActive =
        isClient &&
        ServiceCatalogMeta.matchesClientServiceType(
          effectiveSelectedService,
          clientActiveServiceType,
        );

    final bottomPad = bottomNavClearance(context);
    final router = GoRouter.of(context);
    final canPopRoute = router.canPop();
    final showBackArrow = canPopRoute || _wizardStep == 2;

    return ListenableBuilder(
      listenable: router.routerDelegate,
      builder: (context, child) {
        final canPopNow = router.canPop();
        return PopScope(
          canPop: _wizardStep == 1 && canPopNow,
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) return;
            if (_wizardStep == 2) {
              setState(() => _wizardStep = 1);
            } else if (!router.canPop()) {
              AppNavigation.goBack(context);
            }
          },
          child: child!,
        );
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: isDark ? Brightness.light : Brightness.dark,
          statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
        ),
        child: Scaffold(
          extendBody: true,
          backgroundColor: p.canvas,
          body: Stack(
            children: [
              Column(
                children: [
                  // ---------------- Fixed Clean Header ----------------
                  Container(
                    width: double.infinity,
                    decoration: BoxDecoration(
                      color: p.canvas,
                      border: Border(
                        bottom: BorderSide(color: p.headerBorder, width: 1),
                      ),
                    ),
                    child: SafeArea(
                      bottom: false,
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          showBackArrow ? 6 : 18,
                          12,
                          18,
                          12,
                        ),
                        child: Row(
                          children: [
                            if (showBackArrow)
                              IconButton(
                                onPressed: () {
                                  if (_wizardStep == 2) {
                                    setState(() => _wizardStep = 1);
                                  } else {
                                    AppNavigation.goBack(context);
                                  }
                                },
                                icon: Icon(
                                  Icons.arrow_back_ios_new_rounded,
                                  size: 19,
                                  color: p.textPrimary,
                                ),
                                splashRadius: 22,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 36,
                                  minHeight: 36,
                                ),
                              ),
                            Expanded(
                              child: Text(
                                'Services & Quick Help',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 19,
                                  fontWeight: FontWeight.w700,
                                  color: p.textPrimary,
                                  height: 1.2,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Step $_wizardStep of 2',
                              style: GoogleFonts.outfit(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: p.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  // ---------------- Scrollable Body ----------------
                  Expanded(
                    child: RefreshIndicator(
                      color: p.goldHighlight,
                      backgroundColor: p.surface,
                      onRefresh: () async {
                        servicesProvider.retry();
                      },
                      child: CustomScrollView(
                        physics: const BouncingScrollPhysics(
                          parent: AlwaysScrollableScrollPhysics(),
                        ),
                        slivers: [
                          SliverPadding(
                            padding: EdgeInsets.fromLTRB(16, 16, 16, bottomPad),
                            sliver: SliverList(
                              delegate: SliverChildListDelegate([
                                // 1. 2-Step Guided Match Funnel Hero Card
                                _buildQuickHelpHeroCard(
                                  context,
                                  palette: p,
                                  services: services,
                                  isLoading: isLoading,
                                  selectedTitle: effectiveSelectedService,
                                  isGuest: isGuest,
                                  isClient: isClient,
                                  clientActiveServiceType:
                                      clientActiveServiceType,
                                  selectedIsClientActive:
                                      selectedIsClientActive,
                                ),

                                const SizedBox(height: 22),

                                // 2. "Explore all N services" heading
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      services.isNotEmpty
                                          ? 'Explore all ${services.length} services'
                                          : 'Explore our services',
                                      style: GoogleFonts.outfit(
                                        fontSize: 16.5,
                                        fontWeight: FontWeight.w700,
                                        color: p.textPrimary,
                                      ),
                                    ),
                                    if (isClient)
                                      Text(
                                        'Priority Desk',
                                        style: GoogleFonts.outfit(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: p.accent,
                                        ),
                                      ),
                                  ],
                                ),

                                const SizedBox(height: 12),

                                // 3. Full Service Directory
                                if (isLoading)
                                  _buildListShimmer(p)
                                else if (services.isEmpty)
                                  _buildEmptyState(context, p, servicesProvider)
                                else
                                  ...services.map(
                                    (svc) => Padding(
                                      padding: const EdgeInsets.only(
                                        bottom: 10,
                                      ),
                                      child: _buildServiceRowCard(
                                        context,
                                        service: svc,
                                        palette: p,
                                        isGuest: isGuest,
                                        isClient: isClient,
                                        isClientActiveService:
                                            isClient &&
                                            ServiceCatalogMeta.matchesClientServiceType(
                                              svc.title,
                                              clientActiveServiceType,
                                            ),
                                      ),
                                    ),
                                  ),
                              ]),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),

              // ---------------- Floating Bottom Nav ----------------
              const Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: CustomBottomNav(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildQuickHelpHeroCard(
    BuildContext context, {
    required HomePalette palette,
    required List<ServiceModel> services,
    required bool isLoading,
    required String selectedTitle,
    required bool isGuest,
    required bool isClient,
    required String? clientActiveServiceType,
    required bool selectedIsClientActive,
  }) {
    final p = palette;
    final stepOnePills = services.isEmpty
        ? <ServiceModel>[]
        : <ServiceModel>[...services.take(7), _otherServiceItem];
    final remainingServices = services.length > 7
        ? services.sublist(7)
        : const <ServiceModel>[];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: p.heroBg,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: p.heroAccent.withValues(alpha: 0.35),
          width: 1,
        ),
        boxShadow: p.isDark
            ? null
            : const [
                BoxShadow(
                  color: Color.fromRGBO(45, 35, 25, 0.14),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 2-segment progress bar (matches screenshot)
          Row(
            children: [
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 4,
                  decoration: BoxDecoration(
                    color: p.heroAccent,
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  height: 4,
                  decoration: BoxDecoration(
                    color: _wizardStep == 2
                        ? p.heroAccent
                        : Colors.white.withValues(alpha: 0.20),
                    borderRadius: BorderRadius.circular(99),
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 16),

          AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            switchInCurve: Curves.easeOutCubic,
            switchOutCurve: Curves.easeInCubic,
            child: _wizardStep == 1
                ? _buildStepOneContent(
                    key: const ValueKey('step_1'),
                    palette: p,
                    stepOnePills: stepOnePills,
                    isLoading: isLoading,
                    selectedTitle: selectedTitle,
                    isClient: isClient,
                    clientActiveServiceType: clientActiveServiceType,
                  )
                : _buildStepTwoContent(
                    context,
                    key: const ValueKey('step_2'),
                    palette: p,
                    selectedTitle: selectedTitle,
                    remainingServices: remainingServices,
                    isGuest: isGuest,
                    isClient: isClient,
                    clientActiveServiceType: clientActiveServiceType,
                    selectedIsClientActive: selectedIsClientActive,
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepOneContent({
    required Key key,
    required HomePalette palette,
    required List<ServiceModel> stepOnePills,
    required bool isLoading,
    required String selectedTitle,
    required bool isClient,
    required String? clientActiveServiceType,
  }) {
    final p = palette;

    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          isClient
              ? 'What can we help you with today?'
              : 'Get matched with the right lawyer in 20 sec',
          style: GoogleFonts.outfit(
            fontSize: 16.5,
            fontWeight: FontWeight.w700,
            color: p.heroInk,
            height: 1.25,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Step 1: Pick your legal area',
          style: GoogleFonts.outfit(fontSize: 12.5, color: p.heroMuted),
        ),
        const SizedBox(height: 14),

        if (isLoading && stepOnePills.isEmpty)
          _buildHeroPillsShimmer(p)
        else
          Column(
            children: [
              for (int i = 0; i < stepOnePills.length; i += 2) ...[
                if (i > 0) const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: _buildStepOnePill(
                        service: stepOnePills[i],
                        palette: p,
                        selected: stepOnePills[i].title == selectedTitle,
                        isClientActive:
                            isClient &&
                            stepOnePills[i].title != _otherServiceTitle &&
                            ServiceCatalogMeta.matchesClientServiceType(
                              stepOnePills[i].title,
                              clientActiveServiceType,
                            ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (i + 1 < stepOnePills.length)
                      Expanded(
                        child: _buildStepOnePill(
                          service: stepOnePills[i + 1],
                          palette: p,
                          selected: stepOnePills[i + 1].title == selectedTitle,
                          isClientActive:
                              isClient &&
                              stepOnePills[i + 1].title != _otherServiceTitle &&
                              ServiceCatalogMeta.matchesClientServiceType(
                                stepOnePills[i + 1].title,
                                clientActiveServiceType,
                              ),
                        ),
                      )
                    else
                      const Expanded(child: SizedBox.shrink()),
                  ],
                ),
              ],
            ],
          ),

        const SizedBox(height: 16),

        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: stepOnePills.isEmpty
                ? null
                : () {
                    setState(() {
                      _selectedServiceTitle = selectedTitle;
                      if (selectedTitle != _otherServiceTitle) {
                        _otherPickedServiceTitle = null;
                      }
                      _wizardStep = 2;
                    });
                  },
            style: ElevatedButton.styleFrom(
              backgroundColor: p.heroBtnBg,
              foregroundColor: p.heroBtnInk,
              disabledBackgroundColor: p.heroBtnBg.withValues(alpha: 0.45),
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Flexible(
                  child: Text(
                    'Continue with $selectedTitle',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.outfit(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                const Icon(Icons.arrow_forward_rounded, size: 17),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildStepOnePill({
    required ServiceModel service,
    required HomePalette palette,
    required bool selected,
    required bool isClientActive,
  }) {
    final p = palette;
    final meta = ServiceCatalogMeta.forTitle(service.title);

    return Material(
      color: selected ? p.heroBtnBg : Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? p.heroBtnBg
              : isClientActive
              ? p.heroAccent.withValues(alpha: 0.55)
              : Colors.white.withValues(alpha: 0.14),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => setState(() => _selectedServiceTitle = service.title),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 11),
          child: Row(
            children: [
              Icon(
                meta.icon,
                size: 16,
                color: selected ? p.heroBtnInk : p.heroAccent,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  service.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.outfit(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: selected ? p.heroBtnInk : p.heroInk,
                  ),
                ),
              ),
              if (isClientActive)
                Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.only(left: 4),
                  decoration: BoxDecoration(
                    color: selected ? p.heroBtnInk : const Color(0xFF34D399),
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepTwoContent(
    BuildContext context, {
    required Key key,
    required HomePalette palette,
    required String selectedTitle,
    required List<ServiceModel> remainingServices,
    required bool isGuest,
    required bool isClient,
    required String? clientActiveServiceType,
    required bool selectedIsClientActive,
  }) {
    final p = palette;
    final bool isOtherSelected = selectedTitle == _otherServiceTitle;
    final String resolvedServiceTitle = isOtherSelected
        ? (_otherPickedServiceTitle ?? _otherServiceTitle)
        : selectedTitle;
    final bool resolvedIsClientActive = isOtherSelected
        ? (isClient &&
              _otherPickedServiceTitle != null &&
              ServiceCatalogMeta.matchesClientServiceType(
                resolvedServiceTitle,
                clientActiveServiceType,
              ))
        : selectedIsClientActive;

    return Column(
      key: key,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Service heading + underlined "Change" button (matches screenshot)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          resolvedServiceTitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.outfit(
                            fontSize: 17,
                            fontWeight: FontWeight.w700,
                            color: p.heroInk,
                            height: 1.2,
                          ),
                        ),
                      ),
                      if (resolvedIsClientActive) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: const Color.fromRGBO(52, 211, 153, 0.18),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'Active',
                            style: GoogleFonts.outfit(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF34D399),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    resolvedIsClientActive
                        ? 'Step 2: Describe your query'
                        : 'Step 2: Confirm details & urgency',
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      color: p.heroMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () => setState(() => _wizardStep = 1),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 4),
                child: Text(
                  'Change',
                  style: GoogleFonts.outfit(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: p.heroAccent,
                    decoration: TextDecoration.underline,
                    decorationColor: p.heroAccent,
                  ),
                ),
              ),
            ),
          ],
        ),

        if (resolvedIsClientActive) ...[
          const SizedBox(height: 12),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: p.heroAccent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(color: p.heroAccent.withValues(alpha: 0.35)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Active case · Sends directly to your assigned advocate',
                    style: GoogleFonts.outfit(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w500,
                      color: p.heroInk,
                    ),
                  ),
                ),
                GestureDetector(
                  onTap: () => AppNavigation.openTab(
                    context,
                    AppPathsForScreen.overviewCaseDeskPath,
                  ),
                  child: Text(
                    'Casedesk ›',
                    style: GoogleFonts.outfit(
                      fontSize: 11.8,
                      fontWeight: FontWeight.w700,
                      color: p.heroAccent,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        if (isOtherSelected && remainingServices.isNotEmpty) ...[
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _buildOtherChoiceChip(
                  label: 'Other / Custom',
                  palette: p,
                  selected: _otherPickedServiceTitle == null,
                  onTap: () => setState(() => _otherPickedServiceTitle = null),
                ),
                for (final svc in remainingServices) ...[
                  const SizedBox(width: 6),
                  _buildOtherChoiceChip(
                    label: svc.title,
                    palette: p,
                    selected: _otherPickedServiceTitle == svc.title,
                    onTap: () =>
                        setState(() => _otherPickedServiceTitle = svc.title),
                  ),
                ],
              ],
            ),
          ),
        ],

        const SizedBox(height: 14),

        // Urgency 3-pill selector (an advocate query is sent without it)
        if (!resolvedIsClientActive) ...[
          Row(
            children: [
              for (int i = 0; i < _urgencyOptions.length; i++) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _buildUrgencyPill(
                    label: _urgencyOptions[i],
                    palette: p,
                    selected: _selectedUrgency == _urgencyOptions[i],
                    onTap: () =>
                        setState(() => _selectedUrgency = _urgencyOptions[i]),
                  ),
                ),
              ],
            ],
          ),

          const SizedBox(height: 12),
        ],

        // Role-aware contact bar (User/Client saved contact pill vs Guest inputs)
        if (isGuest)
          Row(
            children: [
              Expanded(
                child: _heroDarkTextField(
                  controller: _guestNameController,
                  hint: 'Your Name',
                  palette: p,
                  capitalization: TextCapitalization.words,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _heroDarkTextField(
                  controller: _guestPhoneController,
                  hint: 'Phone Number',
                  palette: p,
                  keyboardType: TextInputType.phone,
                  formatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(10),
                  ],
                ),
              ),
            ],
          )
        else
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.check_rounded, size: 16, color: p.heroInk),
                const SizedBox(width: 7),
                Expanded(
                  child: RichText(
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    text: TextSpan(
                      style: GoogleFonts.outfit(
                        fontSize: 12.8,
                        color: p.heroMuted,
                      ),
                      children: [
                        const TextSpan(text: 'Using saved contact: '),
                        TextSpan(
                          text: _savedPhone.isNotEmpty
                              ? _formatPhoneDisplay(_savedPhone)
                              : (_savedName.isNotEmpty
                                    ? _savedName
                                    : 'Verified account'),
                          style: GoogleFonts.outfit(
                            fontSize: 12.8,
                            fontWeight: FontWeight.w700,
                            color: p.heroInk,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

        const SizedBox(height: 10),

        // Detail input: mandatory when messaging the advocate, else optional
        _heroDarkTextField(
          controller: _noteController,
          hint: resolvedIsClientActive
              ? _descriptionHint
              : 'Short detail (optional)...',
          palette: p,
          capitalization: TextCapitalization.sentences,
          errorText: resolvedIsClientActive ? _noteError : null,
          onChanged: (_) {
            if (_noteError != null) setState(() => _noteError = null);
          },
        ),

        const SizedBox(height: 14),

        // Bottom CTA button: Submit Request / Book Free Callback / Message Advocate
        Consumer<QueryProvider>(
          builder: (ctx, qProv, _) {
            final busy =
                _isSubmittingHero ||
                qProv.isLoading ||
                qProv.isFileDisputeLoading;
            return SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (resolvedIsClientActive &&
                            _noteController.text.trim().isEmpty) {
                          setState(
                            () => _noteError = _descriptionRequiredError,
                          );
                          return;
                        }
                        setState(() => _isSubmittingHero = true);
                        try {
                          final ok = await _handleSubmit(
                            hostContext: context,
                            serviceTitle: resolvedServiceTitle,
                            urgency: _selectedUrgency,
                            note: _noteController.text,
                            isGuest: isGuest,
                            isClient: isClient,
                            isClientActiveService: resolvedIsClientActive,
                            guestName: _guestNameController.text,
                            guestPhone: _guestPhoneController.text,
                          );
                          if (ok && mounted) {
                            _noteController.clear();
                          }
                        } finally {
                          if (mounted) {
                            setState(() => _isSubmittingHero = false);
                          }
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.heroBtnBg,
                  foregroundColor: p.heroBtnInk,
                  disabledBackgroundColor: p.heroBtnBg.withValues(alpha: 0.55),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: busy
                    ? SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.2,
                          color: p.heroBtnInk,
                        ),
                      )
                    : Text(
                        resolvedIsClientActive
                            ? 'Message Advocate'
                            : isGuest
                            ? 'Sign In'
                            : 'Submit Request',
                        style: GoogleFonts.outfit(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildOtherChoiceChip({
    required String label,
    required HomePalette palette,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = palette;
    return Material(
      color: selected
          ? p.heroAccent.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.06),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(99),
        side: BorderSide(
          color: selected ? p.heroAccent : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(99),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          child: Text(
            label,
            style: GoogleFonts.outfit(
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
              color: selected
                  ? p.heroAccent
                  : p.heroInk.withValues(alpha: 0.86),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUrgencyPill({
    required String label,
    required HomePalette palette,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = palette;
    return Material(
      color: selected
          ? p.heroAccent.withValues(alpha: 0.22)
          : Colors.white.withValues(alpha: 0.05),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(11),
        side: BorderSide(
          color: selected ? p.heroAccent : Colors.white.withValues(alpha: 0.14),
          width: 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(11),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          child: Text(
            label,
            textAlign: TextAlign.center,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.outfit(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: selected
                  ? p.heroAccent
                  : p.heroInk.withValues(alpha: 0.88),
            ),
          ),
        ),
      ),
    );
  }

  Widget _heroDarkTextField({
    required TextEditingController controller,
    required String hint,
    required HomePalette palette,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    final p = palette;
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      inputFormatters: formatters,
      style: GoogleFonts.outfit(fontSize: 13.2, color: p.heroInk),
      cursorColor: p.heroAccent,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.outfit(
          fontSize: 13,
          color: p.heroInk.withValues(alpha: 0.52),
        ),
        errorText: errorText,
        // Light enough to read on the dark hero card in both themes.
        errorStyle: GoogleFonts.outfit(
          fontSize: 12,
          color: const Color(0xFFFCA5A5),
        ),
        filled: true,
        fillColor: Colors.white.withValues(alpha: 0.08),
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 13,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withValues(alpha: 0.18)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: p.heroAccent),
        ),
      ),
    );
  }

  Widget _buildServiceRowCard(
    BuildContext context, {
    required ServiceModel service,
    required HomePalette palette,
    required bool isGuest,
    required bool isClient,
    required bool isClientActiveService,
  }) {
    final p = palette;
    final meta = ServiceCatalogMeta.forTitle(service.title);
    final activeBadgeBg = p.isDark
        ? const Color.fromRGBO(52, 211, 153, 0.16)
        : const Color.fromRGBO(16, 185, 129, 0.12);
    final activeBadgeInk = p.isDark
        ? const Color(0xFF34D399)
        : const Color(0xFF047857);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => _openServiceDetailSheet(
          context,
          service: service,
          palette: p,
          isGuest: isGuest,
          isClient: isClient,
          isClientActiveService: isClientActiveService,
        ),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isClientActiveService ? p.goldHighlight : p.border,
            ),
            boxShadow: p.isDark
                ? null
                : const [
                    BoxShadow(
                      color: Color.fromRGBO(45, 35, 25, 0.05),
                      blurRadius: 10,
                      offset: Offset(0, 2),
                    ),
                  ],
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: p.pillBg,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(meta.icon, size: 19, color: p.accent),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            service.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                              height: 1.2,
                            ),
                          ),
                        ),
                        if (isClientActiveService) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: activeBadgeBg,
                              borderRadius: BorderRadius.circular(99),
                            ),
                            child: Text(
                              'Active',
                              style: GoogleFonts.outfit(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: activeBadgeInk,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      service.preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.outfit(
                        fontSize: 12.5,
                        color: p.textSecondary,
                        height: 1.25,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.chevron_right_rounded, size: 20, color: p.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroPillsShimmer(HomePalette p) {
    return Shimmer.fromColors(
      baseColor: Colors.white.withValues(alpha: 0.08),
      highlightColor: Colors.white.withValues(alpha: 0.16),
      child: Column(
        children: List.generate(
          4,
          (row) => Padding(
            padding: EdgeInsets.only(top: row == 0 ? 0 : 8),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Container(
                    height: 38,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildListShimmer(HomePalette p) {
    return Shimmer.fromColors(
      baseColor: p.shimmerBase,
      highlightColor: p.shimmerHighlight,
      child: Column(
        children: List.generate(
          6,
          (_) => Container(
            height: 66,
            margin: const EdgeInsets.only(bottom: 10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState(
    BuildContext context,
    HomePalette p,
    ServicesProvider servicesProvider,
  ) {
    final err = servicesProvider.errorMessage;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: p.card(),
      child: Column(
        children: [
          Icon(Icons.balance_rounded, size: 32, color: p.accent),
          const SizedBox(height: 10),
          Text(
            err != null
                ? 'Could not load services'
                : 'No services loaded right now',
            style: p.cardTitle,
          ),
          const SizedBox(height: 4),
          Text(
            err ??
                'You can retry loading or reach our legal desk directly on WhatsApp.',
            textAlign: TextAlign.center,
            style: p.caption,
          ),
          const SizedBox(height: 14),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: servicesProvider.retry,
                style: OutlinedButton.styleFrom(
                  foregroundColor: p.accent,
                  side: BorderSide(color: p.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.refresh_rounded, size: 17),
                label: Text(
                  'Retry',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                ),
              ),
              ElevatedButton.icon(
                onPressed: () => FirmContact.whatsapp(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: p.primaryButtonBg,
                  foregroundColor: p.primaryButtonInk,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                icon: const Icon(Icons.chat_rounded, size: 17),
                label: Text(
                  'Chat on WhatsApp',
                  style: GoogleFonts.outfit(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

enum _ServiceSheetResult { submitted, openLoginDialog, openCasedesk }

/// Self-contained modal bottom sheet that owns its [TextEditingController]s and
/// disposes them inside [State.dispose] (only after the modal exit transition
/// finishes and all child [TextField]s have unmounted).
class _ServiceDetailSheet extends StatefulWidget {
  const _ServiceDetailSheet({
    required this.service,
    required this.palette,
    required this.isGuest,
    required this.isClient,
    required this.isClientActiveService,
    required this.savedPhoneDisplay,
    required this.initialGuestName,
    required this.initialGuestPhone,
    required this.urgencyOptions,
    required this.onSubmit,
  });

  final ServiceModel service;
  final HomePalette palette;
  final bool isGuest;
  final bool isClient;
  final bool isClientActiveService;
  final String savedPhoneDisplay;
  final String initialGuestName;
  final String initialGuestPhone;
  final List<String> urgencyOptions;
  final Future<bool> Function({
    required String urgency,
    required String note,
    required String guestName,
    required String guestPhone,
  })
  onSubmit;

  @override
  State<_ServiceDetailSheet> createState() => _ServiceDetailSheetState();
}

class _ServiceDetailSheetState extends State<_ServiceDetailSheet> {
  late String _selectedUrgency;
  late final TextEditingController _noteCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  bool _isSubmitting = false;
  String? _noteError;

  @override
  void initState() {
    super.initState();
    _selectedUrgency = widget.urgencyOptions.first;
    _noteCtrl = TextEditingController();
    _nameCtrl = TextEditingController(text: widget.initialGuestName);
    _phoneCtrl = TextEditingController(text: widget.initialGuestPhone);
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  void _safePop([_ServiceSheetResult? result]) {
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop(result);
    }
  }

  Future<void> _submit() async {
    if (_isSubmitting) return;
    if (widget.isClientActiveService && _noteCtrl.text.trim().isEmpty) {
      setState(() => _noteError = _descriptionRequiredError);
      return;
    }
    setState(() => _isSubmitting = true);
    bool popped = false;
    try {
      final ok = await widget.onSubmit(
        urgency: _selectedUrgency,
        note: _noteCtrl.text,
        guestName: _nameCtrl.text,
        guestPhone: _phoneCtrl.text,
      );
      if (ok && mounted) {
        popped = true;
        _safePop(
          widget.isGuest
              ? _ServiceSheetResult.openLoginDialog
              : _ServiceSheetResult.submitted,
        );
      }
    } finally {
      if (!popped && mounted) {
        setState(() => _isSubmitting = false);
      } else {
        _isSubmitting = false;
      }
    }
  }

  Widget _sheetTextField({
    required TextEditingController controller,
    required String hint,
    required HomePalette palette,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization capitalization = TextCapitalization.none,
    List<TextInputFormatter>? formatters,
    int maxLines = 1,
    String? errorText,
    ValueChanged<String>? onChanged,
  }) {
    return TextField(
      controller: controller,
      onChanged: onChanged,
      keyboardType: keyboardType,
      textCapitalization: capitalization,
      inputFormatters: formatters,
      maxLines: maxLines,
      style: GoogleFonts.outfit(fontSize: 13.5, color: palette.textPrimary),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: GoogleFonts.outfit(fontSize: 13, color: palette.textMuted),
        errorText: errorText,
        filled: true,
        fillColor: palette.surfaceAlt,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 12,
          vertical: 12,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: palette.goldHighlight),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = widget.palette;
    final service = widget.service;
    final meta = ServiceCatalogMeta.forTitle(service.title);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final activeBadgeBg = palette.isDark
        ? const Color.fromRGBO(52, 211, 153, 0.16)
        : const Color.fromRGBO(16, 185, 129, 0.12);
    final activeBadgeInk = palette.isDark
        ? const Color(0xFF34D399)
        : const Color(0xFF047857);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.88,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border(top: BorderSide(color: palette.border)),
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(18, 12, 18, bottomInset + safeBottom + 18),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: palette.border,
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
            const SizedBox(height: 14),

            // Header row
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: palette.pillBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(meta.icon, color: palette.accent, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              service.title,
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: palette.textPrimary,
                                height: 1.2,
                              ),
                            ),
                          ),
                          if (widget.isClientActiveService) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 2,
                              ),
                              decoration: BoxDecoration(
                                color: activeBadgeBg,
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                'Active',
                                style: GoogleFonts.outfit(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: activeBadgeInk,
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text('100% confidential', style: palette.caption),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => _safePop(),
                  icon: Icon(
                    Icons.close_rounded,
                    color: palette.textMuted,
                    size: 22,
                  ),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),

            // Description
            Text(
              service.description.trim().isNotEmpty
                  ? service.description
                  : service.preview,
              style: palette.body.copyWith(fontSize: 13.8, height: 1.45),
            ),

            if (widget.isClientActiveService) ...[
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: palette.pillBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: palette.goldHighlight.withValues(alpha: 0.45),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enrolled Active Service',
                            style: GoogleFonts.outfit(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: palette.accent,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Requests here notify your assigned advocate directly.',
                            style: palette.caption.copyWith(
                              color: palette.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () =>
                          _safePop(_ServiceSheetResult.openCasedesk),
                      style: TextButton.styleFrom(
                        foregroundColor: palette.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                      ),
                      child: Text(
                        'Casedesk ›',
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // Urgency selector (an advocate query is sent as plain text, without it)
            if (!widget.isClientActiveService) ...[
              Text(
                'How urgent is this?',
                style: GoogleFonts.outfit(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: palette.textMuted,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (int i = 0; i < widget.urgencyOptions.length; i++) ...[
                    if (i > 0) const SizedBox(width: 8),
                    Expanded(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => setState(
                          () => _selectedUrgency = widget.urgencyOptions[i],
                        ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            vertical: 9,
                            horizontal: 4,
                          ),
                          decoration: BoxDecoration(
                            color: _selectedUrgency == widget.urgencyOptions[i]
                                ? palette.pillBg
                                : palette.surfaceAlt,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color:
                                  _selectedUrgency == widget.urgencyOptions[i]
                                  ? palette.goldHighlight
                                  : palette.border,
                            ),
                          ),
                          child: Text(
                            widget.urgencyOptions[i],
                            textAlign: TextAlign.center,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color:
                                  _selectedUrgency == widget.urgencyOptions[i]
                                  ? palette.accent
                                  : palette.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),

              const SizedBox(height: 14),
            ],

            // Contact confirmation or Guest quick fields
            if (widget.isGuest)
              Row(
                children: [
                  Expanded(
                    child: _sheetTextField(
                      controller: _nameCtrl,
                      hint: 'Your Name',
                      palette: palette,
                      capitalization: TextCapitalization.words,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _sheetTextField(
                      controller: _phoneCtrl,
                      hint: '10-digit Phone',
                      palette: palette,
                      keyboardType: TextInputType.phone,
                      formatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(10),
                      ],
                    ),
                  ),
                ],
              )
            else
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: palette.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: palette.border),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.check_circle_outline_rounded,
                      size: 16,
                      color: palette.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        widget.savedPhoneDisplay.isNotEmpty
                            ? 'Using saved contact: ${widget.savedPhoneDisplay}'
                            : 'Using your registered account',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.outfit(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: palette.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 10),

            // Detail: mandatory when messaging the advocate, else optional
            _sheetTextField(
              controller: _noteCtrl,
              hint: widget.isClientActiveService
                  ? _descriptionHint
                  : 'Short detail (optional)...',
              palette: palette,
              maxLines: 2,
              capitalization: TextCapitalization.sentences,
              errorText: _noteError,
              onChanged: (_) {
                if (_noteError != null) setState(() => _noteError = null);
              },
            ),

            const SizedBox(height: 16),

            // Submit action button
            Consumer<QueryProvider>(
              builder: (ctx, qProv, _) {
                final busy =
                    _isSubmitting ||
                    qProv.isLoading ||
                    qProv.isFileDisputeLoading;
                return SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: ElevatedButton(
                    onPressed: busy ? null : _submit,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: palette.primaryButtonBg,
                      foregroundColor: palette.primaryButtonInk,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: busy
                        ? SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: palette.primaryButtonInk,
                            ),
                          )
                        : Text(
                            widget.isClientActiveService
                                ? 'Message Advocate'
                                : widget.isGuest
                                ? 'Sign In'
                                : 'Submit Request',
                            style: GoogleFonts.outfit(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                  ),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
