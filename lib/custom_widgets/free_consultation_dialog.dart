import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/models/services_model.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/services/service_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/provider/user_role/real_time_role_provider.dart';
import 'package:ama_legal_solutions/screens/features/services/services_catalog_meta.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

/// Opens the sleek Free Consultation bottom-sheet popup (matching the Services
/// quick-request sheet design) with an upgraded searchable service selector
/// dropdown. Submits to `POST /api/file-dispute`.
Future<bool?> showFreeConsultationDialog(
  BuildContext context, {
  String? initialService,
}) {
  return showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => FreeConsultationDialog(
      hostContext: context,
      initialService: initialService,
    ),
  );
}

class FreeConsultationDialog extends StatefulWidget {
  final BuildContext hostContext;
  final String? initialService;

  const FreeConsultationDialog({
    super.key,
    required this.hostContext,
    this.initialService,
  });

  @override
  State<FreeConsultationDialog> createState() => _FreeConsultationDialogState();
}

class _FreeConsultationDialogState extends State<FreeConsultationDialog> {
  static const List<String> _urgencyOptions = [
    'Today (Urgent)',
    'This Week',
    'Flexible',
  ];

  static const List<String> _fallbackServices = [
    'Loan Settlement',
    'Banking & Finance',
    'Intellectual Property Rights',
    'Entertainment Law',
    'Real Estate',
    'Criminal Law',
    'Corporate Law',
    'Arbitration Law',
    'IT & Cyber Law',
    'Civil Law',
    'Drafting',
    'Litigation',
  ];

  final TextEditingController _noteController = TextEditingController();
  final TextEditingController _searchController = TextEditingController();

  String? _selectedService;
  String _selectedUrgency = _urgencyOptions.first;
  String _savedPhone = '';
  String _searchQuery = '';
  bool _isDropdownOpen = false;
  String? _serviceError;

  @override
  void initState() {
    super.initState();
    final initial = widget.initialService?.trim();
    if (initial != null && initial.isNotEmpty) {
      _selectedService = initial;
    }
    _loadSavedContact();
  }

  @override
  void dispose() {
    _noteController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadSavedContact() async {
    final phone = (await LocalStorageHelper.getString('userPhone') ?? '')
        .trim();
    if (!mounted) return;
    setState(() => _savedPhone = phone);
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

  List<ServiceModel> _buildServiceItems(List<ServiceModel> liveServices) {
    List<ServiceModel> items;
    if (liveServices.isNotEmpty) {
      final idx = liveServices.indexWhere((s) {
        final t = s.title.trim().toLowerCase();
        return t.contains('loan') && t.contains('settlement');
      });
      if (idx > 0) {
        items = [
          liveServices[idx],
          ...liveServices.sublist(0, idx),
          ...liveServices.sublist(idx + 1),
        ];
      } else {
        items = List<ServiceModel>.from(liveServices);
      }
    } else {
      items = _fallbackServices
          .asMap()
          .entries
          .map(
            (e) => ServiceModel(
              id: 'fallback_${e.key}',
              title: e.value,
              preview: '',
              description: '',
              order: e.key,
              isActive: true,
            ),
          )
          .toList();
    }

    final sel = _selectedService?.trim();
    if (sel != null &&
        sel.isNotEmpty &&
        !items.any((s) => s.title.toLowerCase() == sel.toLowerCase())) {
      items = [
        ServiceModel(
          id: 'initial_custom',
          title: sel,
          preview: '',
          description: '',
          order: -1,
          isActive: true,
        ),
        ...items,
      ];
    }
    return items;
  }

  ServiceModel? _findSelectedModel(List<ServiceModel> items) {
    final sel = _selectedService?.trim().toLowerCase();
    if (sel == null || sel.isEmpty) return null;
    for (final s in items) {
      if (s.title.trim().toLowerCase() == sel) return s;
    }
    return null;
  }

  void _dismissSheet([bool? result]) {
    if (!mounted) return;
    final route = ModalRoute.of(context);
    if (route != null && route.isActive) {
      if (route.isCurrent) {
        Navigator.of(context).pop(result);
      } else {
        Navigator.of(context).removeRoute(route);
      }
    }
  }

  Future<void> _submit(QueryProvider provider) async {
    if (provider.isLoading || provider.isFileDisputeLoading) return;
    FocusManager.instance.primaryFocus?.unfocus();

    if (_selectedService == null || _selectedService!.trim().isEmpty) {
      setState(() {
        _serviceError = 'Please select a service to continue';
        _isDropdownOpen = true;
      });
      return;
    }

    final realTimeRole = context.read<RealTimeRoleProvider>().actualRole;
    final storedRole = await LocalStorageHelper.getString('userRole');
    final role = (storedRole != null && storedRole.trim().isNotEmpty)
        ? storedRole.trim()
        : (realTimeRole != null && realTimeRole.trim().isNotEmpty)
        ? realTimeRole.trim()
        : 'user';

    final phone = _savedPhone.isNotEmpty
        ? _savedPhone
        : (await LocalStorageHelper.getString('userPhone') ?? '').trim();
    final rawName = (await LocalStorageHelper.getString('userName') ?? '')
        .trim();
    final name = rawName.isNotEmpty ? rawName : 'User';

    if (phone.isEmpty) {
      if (!mounted) return;
      showCustomMessage(
        context,
        'Could not find your registered phone number. Please log in again.',
        true,
      );
      return;
    }

    final urgencyTag = '[${_selectedUrgency.trim().toUpperCase()}]';
    final cleanNote = _noteController.text.trim();
    final structuredQuery = cleanNote.isNotEmpty
        ? '$urgencyTag $cleanNote'
        : urgencyTag;

    if (!mounted) return;
    final ok = await provider.raiseQuery(
      context: context,
      role: role,
      phone: phone,
      name: name,
      queryText: structuredQuery,
      selectedService: _selectedService,
      fileDispute: true,
      customSuccessMessage:
          'Consultation request received! A legal expert will call you shortly.',
      showSuccessToast: false,
    );

    if (ok) {
      final successMsg =
          provider.successMessage ??
          'Consultation request received! A legal expert will call you shortly.';
      if (mounted) {
        _noteController.clear();
        _dismissSheet(true);
      }
      if (widget.hostContext.mounted) {
        showCustomMessage(widget.hostContext, successMsg, false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final p = HomePalette(isDark);
    final liveServices = context.watch<ServicesProvider>().services;
    final allServices = _buildServiceItems(liveServices);
    final selectedModel = _findSelectedModel(allServices);
    final selectedMeta = _selectedService != null
        ? ServiceCatalogMeta.forTitle(_selectedService!)
        : null;

    final filteredServices = _searchQuery.trim().isEmpty
        ? allServices
        : allServices
              .where(
                (s) =>
                    s.title.toLowerCase().contains(
                      _searchQuery.trim().toLowerCase(),
                    ) ||
                    s.preview.toLowerCase().contains(
                      _searchQuery.trim().toLowerCase(),
                    ),
              )
              .toList();

    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final safeBottom = MediaQuery.of(context).padding.bottom;
    final errorColor = isDark
        ? const Color(0xFFF87171)
        : const Color(0xFFB91C1C);

    final descriptionText =
        (selectedModel != null && selectedModel.description.trim().isNotEmpty)
        ? selectedModel.description.trim()
        : (selectedModel != null && selectedModel.preview.trim().isNotEmpty)
        ? selectedModel.preview.trim()
        : 'Tell us your legal issue. A verified lawyer will review it and call you back promptly.';

    return Consumer<QueryProvider>(
      builder: (context, qProv, _) {
        final busy = qProv.isLoading || qProv.isFileDisputeLoading;

        return PopScope(
          canPop: !busy,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.90,
            ),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(24),
              ),
              border: Border(top: BorderSide(color: p.border)),
            ),
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                18,
                12,
                18,
                bottomInset + safeBottom + 18,
              ),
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
                        color: p.border,
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Header row (matches Services request sheet)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: p.pillBg,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: AnimatedSwitcher(
                          duration: const Duration(milliseconds: 180),
                          child: Icon(
                            selectedMeta?.icon ?? Icons.balance_rounded,
                            key: ValueKey(_selectedService ?? '__default__'),
                            color: p.accent,
                            size: 22,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _selectedService ?? 'Free Consultation',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.outfit(
                                fontSize: 18,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                                height: 1.2,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text('100% confidential', style: p.caption),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: busy ? null : () => _dismissSheet(),
                        icon: Icon(
                          Icons.close_rounded,
                          color: p.textMuted,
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
                  AnimatedSize(
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topLeft,
                    child: Text(
                      descriptionText,
                      style: p.body.copyWith(fontSize: 13.8, height: 1.45),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Upgraded Select Service Dropdown
                  Text(
                    'Select Service',
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Dropdown trigger
                  Material(
                    color: _isDropdownOpen ? p.surface : p.surfaceAlt,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                      side: BorderSide(
                        color: _serviceError != null
                            ? errorColor
                            : (_isDropdownOpen || _selectedService != null)
                            ? p.goldHighlight
                            : p.border,
                        width: _isDropdownOpen ? 1.4 : 1.0,
                      ),
                    ),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: busy
                          ? null
                          : () {
                              FocusManager.instance.primaryFocus?.unfocus();
                              setState(() {
                                _isDropdownOpen = !_isDropdownOpen;
                                if (!_isDropdownOpen) {
                                  _searchQuery = '';
                                  _searchController.clear();
                                }
                              });
                            },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: _selectedService != null
                                    ? p.pillBg
                                    : p.surface,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: Icon(
                                selectedMeta?.icon ?? Icons.grid_view_rounded,
                                size: 16,
                                color: _selectedService != null
                                    ? p.accent
                                    : p.textMuted,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                _selectedService ?? 'Choose a legal service...',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 13.8,
                                  fontWeight: _selectedService != null
                                      ? FontWeight.w600
                                      : FontWeight.w500,
                                  color: _selectedService != null
                                      ? p.textPrimary
                                      : p.textMuted,
                                ),
                              ),
                            ),
                            if (selectedMeta != null) ...[
                              const SizedBox(width: 6),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 7,
                                  vertical: 2.5,
                                ),
                                decoration: BoxDecoration(
                                  color: p.pillBg,
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  selectedMeta.responseSla,
                                  style: GoogleFonts.outfit(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: p.accent,
                                  ),
                                ),
                              ),
                            ],
                            const SizedBox(width: 6),
                            AnimatedRotation(
                              turns: _isDropdownOpen ? 0.5 : 0.0,
                              duration: const Duration(milliseconds: 180),
                              child: Icon(
                                Icons.keyboard_arrow_down_rounded,
                                size: 22,
                                color: _isDropdownOpen
                                    ? p.accent
                                    : p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),

                  if (_serviceError != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      _serviceError!,
                      style: GoogleFonts.outfit(
                        fontSize: 12,
                        color: errorColor,
                      ),
                    ),
                  ],

                  // Expandable custom service picker list
                  AnimatedSize(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOutCubic,
                    alignment: Alignment.topCenter,
                    child: _isDropdownOpen
                        ? Container(
                            margin: const EdgeInsets.only(top: 8),
                            decoration: BoxDecoration(
                              color: p.surface,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: p.goldHighlight.withValues(alpha: 0.45),
                              ),
                              boxShadow: isDark
                                  ? null
                                  : const [
                                      BoxShadow(
                                        color: Color.fromRGBO(45, 35, 25, 0.09),
                                        blurRadius: 14,
                                        offset: Offset(0, 6),
                                      ),
                                    ],
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                // Compact inline search box
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    10,
                                    10,
                                    10,
                                    6,
                                  ),
                                  child: TextField(
                                    controller: _searchController,
                                    onChanged: (val) =>
                                        setState(() => _searchQuery = val),
                                    style: GoogleFonts.outfit(
                                      fontSize: 13,
                                      color: p.textPrimary,
                                    ),
                                    decoration: InputDecoration(
                                      hintText: 'Search legal service...',
                                      hintStyle: GoogleFonts.outfit(
                                        fontSize: 12.8,
                                        color: p.textMuted,
                                      ),
                                      prefixIcon: Icon(
                                        Icons.search_rounded,
                                        size: 18,
                                        color: p.textMuted,
                                      ),
                                      suffixIcon: _searchQuery.isNotEmpty
                                          ? IconButton(
                                              onPressed: () {
                                                _searchController.clear();
                                                setState(
                                                  () => _searchQuery = '',
                                                );
                                              },
                                              icon: Icon(
                                                Icons.close_rounded,
                                                size: 16,
                                                color: p.textMuted,
                                              ),
                                              padding: EdgeInsets.zero,
                                              constraints: const BoxConstraints(
                                                minWidth: 28,
                                                minHeight: 28,
                                              ),
                                            )
                                          : null,
                                      filled: true,
                                      fillColor: p.surfaceAlt,
                                      isDense: true,
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 9,
                                          ),
                                      border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: p.border),
                                      ),
                                      enabledBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(color: p.border),
                                      ),
                                      focusedBorder: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(10),
                                        borderSide: BorderSide(
                                          color: p.goldHighlight,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),

                                // Scrollable options
                                ConstrainedBox(
                                  constraints: const BoxConstraints(
                                    maxHeight: 210,
                                  ),
                                  child: filteredServices.isEmpty
                                      ? Padding(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 18,
                                            horizontal: 12,
                                          ),
                                          child: Text(
                                            'No matching service found',
                                            style: p.caption,
                                          ),
                                        )
                                      : ListView.separated(
                                          primary: false,
                                          shrinkWrap: true,
                                          physics:
                                              const ClampingScrollPhysics(),
                                          padding: const EdgeInsets.fromLTRB(
                                            8,
                                            2,
                                            8,
                                            8,
                                          ),
                                          itemCount: filteredServices.length,
                                          separatorBuilder: (_, __) =>
                                              const SizedBox(height: 4),
                                          itemBuilder: (_, idx) {
                                            final item = filteredServices[idx];
                                            final meta =
                                                ServiceCatalogMeta.forTitle(
                                                  item.title,
                                                );
                                            final isSelected =
                                                _selectedService
                                                    ?.toLowerCase() ==
                                                item.title.toLowerCase();

                                            return Material(
                                              color: isSelected
                                                  ? p.pillBg
                                                  : Colors.transparent,
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              child: InkWell(
                                                borderRadius:
                                                    BorderRadius.circular(10),
                                                onTap: () {
                                                  setState(() {
                                                    _selectedService =
                                                        item.title;
                                                    _serviceError = null;
                                                    _isDropdownOpen = false;
                                                    _searchQuery = '';
                                                    _searchController.clear();
                                                  });
                                                },
                                                child: Padding(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 10,
                                                        vertical: 9,
                                                      ),
                                                  child: Row(
                                                    children: [
                                                      Container(
                                                        width: 30,
                                                        height: 30,
                                                        decoration: BoxDecoration(
                                                          color: isSelected
                                                              ? p.surface
                                                              : p.surfaceAlt,
                                                          borderRadius:
                                                              BorderRadius.circular(
                                                                8,
                                                              ),
                                                        ),
                                                        child: Icon(
                                                          meta.icon,
                                                          size: 16,
                                                          color: p.accent,
                                                        ),
                                                      ),
                                                      const SizedBox(width: 10),
                                                      Expanded(
                                                        child: Column(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .start,
                                                          children: [
                                                            Text(
                                                              item.title,
                                                              maxLines: 1,
                                                              overflow:
                                                                  TextOverflow
                                                                      .ellipsis,
                                                              style: GoogleFonts.outfit(
                                                                fontSize: 13.5,
                                                                fontWeight:
                                                                    isSelected
                                                                    ? FontWeight
                                                                          .w600
                                                                    : FontWeight
                                                                          .w500,
                                                                color:
                                                                    isSelected
                                                                    ? p.accent
                                                                    : p.textPrimary,
                                                              ),
                                                            ),
                                                            if (item.preview
                                                                .trim()
                                                                .isNotEmpty)
                                                              Text(
                                                                item.preview
                                                                    .trim(),
                                                                maxLines: 1,
                                                                overflow:
                                                                    TextOverflow
                                                                        .ellipsis,
                                                                style: p.caption
                                                                    .copyWith(
                                                                      fontSize:
                                                                          11.3,
                                                                    ),
                                                              ),
                                                          ],
                                                        ),
                                                      ),
                                                      const SizedBox(width: 8),
                                                      if (isSelected)
                                                        Icon(
                                                          Icons
                                                              .check_circle_rounded,
                                                          size: 18,
                                                          color: p.accent,
                                                        )
                                                      else
                                                        Text(
                                                          meta.responseSla,
                                                          style: p.caption
                                                              .copyWith(
                                                                fontSize: 11,
                                                              ),
                                                        ),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                            );
                                          },
                                        ),
                                ),
                              ],
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  const SizedBox(height: 16),

                  // Urgency selector (matches Services request sheet)
                  Text(
                    'How urgent is this?',
                    style: GoogleFonts.outfit(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: p.textMuted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (int i = 0; i < _urgencyOptions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 8),
                        Expanded(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: busy
                                ? null
                                : () => setState(
                                    () => _selectedUrgency = _urgencyOptions[i],
                                  ),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                vertical: 9,
                                horizontal: 4,
                              ),
                              decoration: BoxDecoration(
                                color: _selectedUrgency == _urgencyOptions[i]
                                    ? p.pillBg
                                    : p.surfaceAlt,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: _selectedUrgency == _urgencyOptions[i]
                                      ? p.goldHighlight
                                      : p.border,
                                ),
                              ),
                              child: Text(
                                _urgencyOptions[i],
                                textAlign: TextAlign.center,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.outfit(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w600,
                                  color: _selectedUrgency == _urgencyOptions[i]
                                      ? p.accent
                                      : p.textSecondary,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),

                  const SizedBox(height: 14),

                  // Saved contact confirmation bar
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: p.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.check_circle_outline_rounded,
                          size: 16,
                          color: p.accent,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _savedPhone.isNotEmpty
                                ? 'Using saved contact: ${_formatPhoneDisplay(_savedPhone)}'
                                : 'Using your registered account',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.outfit(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w500,
                              color: p.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 10),

                  // Optional short detail input
                  TextField(
                    controller: _noteController,
                    enabled: !busy,
                    maxLines: 2,
                    textCapitalization: TextCapitalization.sentences,
                    style: GoogleFonts.outfit(
                      fontSize: 13.5,
                      color: p.textPrimary,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Short detail (optional)...',
                      hintStyle: GoogleFonts.outfit(
                        fontSize: 13,
                        color: p.textMuted,
                      ),
                      filled: true,
                      fillColor: p.surfaceAlt,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: p.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: p.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: p.goldHighlight),
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  // Submit Request button
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: ElevatedButton(
                      onPressed: busy ? null : () => _submit(qProv),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: p.primaryButtonBg,
                        foregroundColor: p.primaryButtonInk,
                        disabledBackgroundColor: p.primaryButtonBg.withValues(
                          alpha: 0.6,
                        ),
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
                                color: p.primaryButtonInk,
                              ),
                            )
                          : Text(
                              'Submit Request',
                              style: GoogleFonts.outfit(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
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
}
