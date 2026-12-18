import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';

import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class DarkRaiseQueryScreen extends StatefulWidget {
  final bool? isQuestionPosting;
  final bool? isFilingDispute;
  final String? initialService;
  const DarkRaiseQueryScreen({
    super.key,
    this.isQuestionPosting,
    this.isFilingDispute,
    this.initialService,
  });

  @override
  State<DarkRaiseQueryScreen> createState() => _DarkRaiseQueryScreenState();
}

class _DarkRaiseQueryScreenState extends State<DarkRaiseQueryScreen> {
  final TextEditingController _queryController = TextEditingController();

  String? selectedService;
  bool isQuestedPosted = false;
  bool _isSubmitting = false;
  final List<String> services = [
    "Banking & Finance",
    "Loan Settlement",
    "Intellectual Property Rights",
    "Entertainment Law",
    "Real Estate",
    "Criminal Law",
    "Corporate Law",
    "Arbitration Law",
    "IT & Cyber Law",
    "Civil Law",
    "Drafting",
    "Litigation",
  ];

  @override
  void initState() {
    super.initState();
    final s = widget.initialService;
    if (s != null && services.contains(s)) selectedService = s;
  }

  @override
  void dispose() {
    _queryController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height;
    const scaleFactor = 0.85;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        statusBarBrightness: Brightness.dark,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFF121417),
        body: SafeArea(
          child: Column(
            children: [
              /// Fixed Custom AppBar
              Container(
                decoration: const BoxDecoration(
                  color: Color(0xFF121417),
                  border: Border(
                    bottom: BorderSide(color: Color(0xFF292D34), width: 1),
                  ),
                ),
                padding: EdgeInsets.symmetric(
                  vertical: screenHeight * 0.012 * scaleFactor,
                ),
                child: Row(
                  children: [
                    IconButton(
                      padding: EdgeInsets.zero, // remove default padding

                      icon: Image.asset(
                        AppAssets.backArrowIcon,
                        width: screenWidth * 0.06,
                        height: screenWidth * 0.06,
                        fit: BoxFit.contain,
                        color: const Color(0xFFECE7DF),
                      ),
                      onPressed: () => AppNavigation.goBack(context),
                      splashRadius: 24, // optional, makes tap area bigger
                    ),

                    SizedBox(width: screenWidth * 0.02 * scaleFactor),
                    Text(
                      (widget.isQuestionPosting != null &&
                              widget.isQuestionPosting == true)
                          ? "Ask a Question"
                          : widget.isFilingDispute == true
                          ? "Free Consultation"
                          : "Talk to a Lawyer",
                      style: GoogleFonts.outfit(
                        fontSize: screenWidth * 0.062 * scaleFactor,
                        fontWeight: FontWeight.w600,
                        color: const Color(0xFFECE7DF),
                      ),
                    ),
                  ],
                ),
              ),

              /// Scrollable content below
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(
                    horizontal: screenWidth * 0.04 * scaleFactor,
                    vertical: screenHeight * 0.02 * scaleFactor,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      /// Subtext
                      SizedBox(
                        width: screenWidth * 0.9 * scaleFactor,
                        child: Text(
                          (widget.isQuestionPosting == true)
                              ? "Ask anything about your legal issue. Our experts usually reply within 45 minutes."
                              : "Tell us your problem. A legal expert will review it and get back to you.",
                          textAlign: TextAlign.center,
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.048 * scaleFactor,
                            fontWeight: FontWeight.w400,
                            color: const Color(0xFFB9B4AC),
                            height: 1.35,
                          ),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.04 * scaleFactor),

                      if (widget.isFilingDispute == true)
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                left: screenWidth * 0.01 * scaleFactor,
                                bottom: screenHeight * 0.015 * scaleFactor,
                              ),
                              child: Text(
                                "Select Service",
                                style: GoogleFonts.outfit(
                                  fontSize: screenWidth * 0.052 * scaleFactor,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFECE7DF),
                                ),
                              ),
                            ),

                            Container(
                              width: double.infinity,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                color: const Color(0xFF1B1E23),
                                border: Border.all(
                                  color: const Color(0xFF2A2E35),
                                ),
                              ),
                              padding: EdgeInsets.symmetric(
                                horizontal: screenWidth * 0.05,
                                vertical: screenHeight * 0.004,
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: selectedService,
                                  dropdownColor: const Color(0xFF1B1E23),
                                  icon: const Icon(
                                    Icons.arrow_drop_down,
                                    color: Color(0xFFB9B4AC),
                                  ),
                                  isExpanded: true,
                                  borderRadius: BorderRadius.circular(16),
                                  hint: Text(
                                    "Select a Service",
                                    style: GoogleFonts.outfit(
                                      fontSize: screenWidth * 0.04,
                                      fontWeight: FontWeight.w400,
                                      color: const Color(0xFF9A968F),
                                    ),
                                  ),
                                  style: GoogleFonts.outfit(
                                    fontSize: screenWidth * 0.04,
                                    color: const Color(0xFFECE7DF),
                                  ),
                                  onChanged: (value) {
                                    setState(() {
                                      selectedService = value;
                                    });
                                  },
                                  items: services
                                      .map(
                                        (service) => DropdownMenuItem(
                                          value: service,
                                          child: Text(service),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ),

                            SizedBox(height: screenHeight * 0.03 * scaleFactor),
                          ],
                        ),

                      /// Query Label
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: EdgeInsets.only(
                            left: screenWidth * 0.01 * scaleFactor,
                          ),
                          child: Text(
                            (widget.isQuestionPosting != null &&
                                    widget.isQuestionPosting == true)
                                ? "Question"
                                : "Query",
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.052 * scaleFactor,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFECE7DF),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(height: screenHeight * 0.015 * scaleFactor),

                      /// Query Card
                      Container(
                        width: double.infinity,
                        height: screenHeight * 0.28,
                        padding: EdgeInsets.symmetric(
                          horizontal: screenWidth * 0.05,
                          vertical: screenHeight * 0.02,
                        ),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16),
                          color: const Color(0xFF1B1E23),
                          border: Border.all(color: const Color(0xFF2A2E35)),
                        ),
                        child: TextField(
                          controller: _queryController,
                          expands: true,
                          maxLines: null,
                          textInputAction: TextInputAction.done,
                          textAlignVertical: TextAlignVertical.top,
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.04,
                            color: const Color(0xFFECE7DF),
                            fontWeight: FontWeight.w400,
                          ),
                          decoration: InputDecoration(
                            hintText:
                                (widget.isQuestionPosting != null &&
                                    widget.isQuestionPosting == true)
                                ? "Ask a Question"
                                : "Raise your Query...",
                            hintStyle: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.04,
                              color: const Color(0xFF9A968F),
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),

                      SizedBox(height: screenHeight * 0.03 * scaleFactor),
                      if (widget.isQuestionPosting == null ||
                          widget.isQuestionPosting == false)
                        /// Submit Button
                        /// Submit Button with Provider integration
                        Consumer<QueryProvider>(
                          builder: (context, provider, _) {
                            final busy = provider.isLoading || _isSubmitting;
                            return SizedBox(
                              width: screenWidth * 0.95 * scaleFactor,
                              height: screenHeight * 0.07 * scaleFactor,
                              child: ElevatedButton(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        final queryText = _queryController.text
                                            .trim();
                                        if (selectedService == null &&
                                            widget.isFilingDispute == true) {
                                          showCustomMessage(
                                            context,
                                            "Please select service",
                                            true,
                                          );
                                          return;
                                        }
                                        if (queryText.isEmpty) {
                                          showCustomMessage(
                                            context,
                                            "Please enter a query",
                                            true,
                                          );
                                          return;
                                        }
                                        setState(() => _isSubmitting = true);
                                        try {
                                          final role =
                                              (await LocalStorageHelper.getString(
                                                        "userRole",
                                                      ) ??
                                                      '')
                                                  .trim();
                                          final phone =
                                              (await LocalStorageHelper.getString(
                                                        "userPhone",
                                                      ) ??
                                                      '')
                                                  .trim();
                                          final name =
                                              (await LocalStorageHelper.getString(
                                                        "userName",
                                                      ) ??
                                                      '')
                                                  .trim();
                                          if (!context.mounted) return;
                                          if (phone.isEmpty) {
                                            showCustomMessage(
                                              context,
                                              "Session expired. Please log in again.",
                                              true,
                                            );
                                            return;
                                          }
                                          final isDispute =
                                              widget.isFilingDispute == true;
                                          final success = await provider
                                              .raiseQuery(
                                                context: context,
                                                role: role,
                                                phone: phone,
                                                name: name,
                                                queryText: queryText,
                                                selectedService: isDispute
                                                    ? selectedService
                                                    : null,
                                                fileDispute: isDispute,
                                              );
                                          if (!context.mounted) return;
                                          if (success) {
                                            _queryController.clear();
                                            AppNavigation.goBack(
                                              context,
                                              result: true,
                                            );
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(
                                              () => _isSubmitting = false,
                                            );
                                          } else {
                                            _isSubmitting = false;
                                          }
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    vertical: screenHeight * 0.018,
                                  ),
                                  backgroundColor: const Color(0xFFF2CE63),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  elevation: 0,
                                ),
                                child: Ink(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Center(
                                    child: busy
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Color(0xFF121417),
                                            ),
                                          )
                                        : Text(
                                            "Submit",
                                            style: GoogleFonts.outfit(
                                              fontSize:
                                                  screenWidth *
                                                  0.05 *
                                                  scaleFactor,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF121417),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            );
                          },
                        )
                      else
                        Consumer<QuestionProvider>(
                          builder: (context, provider, _) {
                            final busy = provider.isLoading || _isSubmitting;
                            return SizedBox(
                              width: screenWidth * 0.95 * scaleFactor,
                              height: screenHeight * 0.07 * scaleFactor,
                              child: ElevatedButton(
                                onPressed: busy
                                    ? null
                                    : () async {
                                        final content = _queryController.text
                                            .trim();
                                        if (content.isEmpty) {
                                          showCustomMessage(
                                            context,
                                            "Please enter your question",
                                            true,
                                          );
                                          return;
                                        }
                                        setState(() => _isSubmitting = true);
                                        try {
                                          final phone =
                                              (await LocalStorageHelper.getString(
                                                        "userPhone",
                                                      ) ??
                                                      '')
                                                  .trim();
                                          final role =
                                              (await LocalStorageHelper.getString(
                                                        "userRole",
                                                      ) ??
                                                      '')
                                                  .trim();
                                          final name =
                                              (await LocalStorageHelper.getString(
                                                        "userName",
                                                      ) ??
                                                      '')
                                                  .trim();
                                          final profilePhotoUrl =
                                              await LocalStorageHelper.getString(
                                                "profile_photo_url",
                                              );
                                          if (!context.mounted) return;
                                          if (phone.isEmpty || role.isEmpty) {
                                            showCustomMessage(
                                              context,
                                              "Session expired. Please log in again.",
                                              true,
                                            );
                                            return;
                                          }
                                          final userId = "${role}_$phone";
                                          final posted = await provider
                                              .createQuestion(
                                                context,
                                                userId: userId,
                                                userName: name.isNotEmpty
                                                    ? name
                                                    : 'AMA Member',
                                                userRole: role,
                                                phone: phone,
                                                content: content,
                                                profileImgUrl: profilePhotoUrl,
                                              );
                                          if (!context.mounted) return;
                                          if (posted) {
                                            _queryController.clear();
                                            setState(() {
                                              isQuestedPosted = true;
                                              selectedService = null;
                                            });
                                            AppNavigation.goBack(
                                              context,
                                              result: true,
                                            );
                                          }
                                        } finally {
                                          if (mounted) {
                                            setState(
                                              () => _isSubmitting = false,
                                            );
                                          } else {
                                            _isSubmitting = false;
                                          }
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  padding: EdgeInsets.symmetric(
                                    vertical: screenHeight * 0.018,
                                  ),
                                  backgroundColor: const Color(0xFFF2CE63),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  elevation: 0,
                                ),
                                child: Ink(
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                  ),
                                  child: Center(
                                    child: busy
                                        ? const SizedBox(
                                            width: 22,
                                            height: 22,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2.5,
                                              color: Color(0xFF121417),
                                            ),
                                          )
                                        : Text(
                                            "Submit",
                                            style: GoogleFonts.outfit(
                                              fontSize:
                                                  screenWidth *
                                                  0.05 *
                                                  scaleFactor,
                                              fontWeight: FontWeight.w600,
                                              color: const Color(0xFF121417),
                                            ),
                                          ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
