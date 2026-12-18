import 'package:ama_legal_solutions/config/constants/app_assets_constants.dart';
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';

import 'package:ama_legal_solutions/custom_widgets/golden_light_theme_layout.dart';
import 'package:ama_legal_solutions/db/storage/local/local_storage_helper.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/routes/app_navigation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class LightRaiseQueryScreen extends StatefulWidget {
  final bool? isQuestionPosting;
  final bool? isFilingDispute;
  final String? initialService;
  const LightRaiseQueryScreen({
    super.key,
    this.isQuestionPosting,
    this.isFilingDispute,
    this.initialService,
  });

  @override
  State<LightRaiseQueryScreen> createState() => _LightRaiseQueryScreenState();
}

class _LightRaiseQueryScreenState extends State<LightRaiseQueryScreen> {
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
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
      ),
      child: Scaffold(
        backgroundColor: const Color(0xFFFBF7EE),
        appBar: AppBar(
          elevation: 0,
          backgroundColor: const Color(0xFFFBF7EE),
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: false,
          systemOverlayStyle: const SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: Brightness.dark,
            statusBarBrightness: Brightness.light,
          ),
          shape: const Border(
            bottom: BorderSide(color: Color(0xFFEAE0CD), width: 1),
          ),
          titleSpacing: 0,
          toolbarHeight: kToolbarHeight,
          title: Row(
            children: [
              IconButton(
                padding: EdgeInsets.zero, // remove default padding

                icon: Image.asset(
                  AppAssets.backArrowIcon,
                  width: screenWidth * 0.06,
                  height: screenWidth * 0.06,
                  fit: BoxFit.contain,
                  color: const Color(0xFF2D2319),
                ),
                onPressed: () => AppNavigation.goBack(context),
                splashRadius: 24, // optional, makes tap area bigger
              ),

              // SizedBox(width: screenWidth * 0.02 * scaleFactor),
              Text(
                (widget.isQuestionPosting != null &&
                        widget.isQuestionPosting == true)
                    ? "Ask a Question"
                    : widget.isFilingDispute == true
                    ? "Free Consultation"
                    : "Talk to a Lawyer",
                style: GoogleFonts.outfit(
                  fontSize: screenWidth * 0.055,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF2D2319),
                ),
              ),
            ],
          ),
        ),

        body: SafeArea(
          child: GradientTopLayout(
            screenName: "home",
            child: SingleChildScrollView(
              padding: const EdgeInsets.only(bottom: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  SizedBox(height: screenHeight * 0.02),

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
                        color: const Color(0xFF5F5347),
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
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04 * scaleFactor,
                            vertical: screenHeight * 0.010 * scaleFactor,
                          ),
                          child: Text(
                            "Select Service",
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.052 * scaleFactor,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF2D2319),
                            ),
                          ),
                        ),
                        Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: screenWidth * 0.04 * scaleFactor,
                            vertical: screenHeight * 0.010 * scaleFactor,
                          ),
                          child: Container(
                            width: double.infinity,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              color: Colors.white,
                              border: Border.all(
                                color: const Color(0xFFE9DFCC),
                              ),
                            ),
                            padding: EdgeInsets.symmetric(
                              horizontal: screenWidth * 0.05 * scaleFactor,
                              vertical: screenHeight * 0.010 * scaleFactor,
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedService,
                                dropdownColor: Colors.white,
                                icon: const Icon(
                                  Icons.arrow_drop_down,
                                  color: Color(0xFF5F5347),
                                ),
                                isExpanded: true,
                                borderRadius: BorderRadius.circular(16),
                                hint: Text(
                                  "Select a Service",
                                  style: GoogleFonts.outfit(
                                    fontSize: screenWidth * 0.04,
                                    color: const Color(0xFF766A5C),
                                  ),
                                ),
                                style: GoogleFonts.outfit(
                                  fontSize: screenWidth * 0.04,
                                  color: const Color(0xFF2D2319),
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
                        ),

                        SizedBox(height: screenHeight * 0.03 * scaleFactor),
                      ],
                    ),

                  /// Query Label
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: screenWidth * 0.04 * scaleFactor,
                        vertical: screenHeight * 0.010 * scaleFactor,
                      ),

                      child: Text(
                        (widget.isQuestionPosting != null &&
                                widget.isQuestionPosting == true)
                            ? "Question"
                            : "Query",
                        style: GoogleFonts.outfit(
                          fontSize: screenWidth * 0.052 * scaleFactor,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFF2D2319),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: screenHeight * 0.015 * scaleFactor),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: screenWidth * 0.04 * scaleFactor,
                      vertical: screenHeight * 0.010 * scaleFactor,
                    ),
                    child:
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
                            color: Colors.white,
                            border: Border.all(color: const Color(0xFFE9DFCC)),
                          ),
                          child: TextField(
                            controller: _queryController,
                            expands: true,
                            maxLines: null,
                            textInputAction: TextInputAction.done,
                            textAlignVertical: TextAlignVertical.top,
                            style: GoogleFonts.outfit(
                              fontSize: screenWidth * 0.04,
                              color: const Color(0xFF2D2319),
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
                                color: const Color(0xFF766A5C),
                              ),
                              border: InputBorder.none,
                            ),
                          ),
                        ),
                  ),
                  SizedBox(height: screenHeight * 0.03 * scaleFactor),
                  if (widget.isQuestionPosting == null ||
                      widget.isQuestionPosting == false)
                    /// Submit Button
                    ///
                    Consumer<QueryProvider>(
                      builder: (context, provider, _) {
                        final busy = provider.isLoading || _isSubmitting;
                        return SizedBox(
                          width: screenWidth * 0.9 * scaleFactor,
                          height: screenHeight * 0.06 * scaleFactor,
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
                                      final success = await provider.raiseQuery(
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
                                        setState(() => _isSubmitting = false);
                                      } else {
                                        _isSubmitting = false;
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              elevation: 0,
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: const Color(0xFF2D2319),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Center(
                                child: busy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Color(0xFFFFFBF1),
                                        ),
                                      )
                                    : Text(
                                        "Submit",
                                        style: GoogleFonts.outfit(
                                          fontSize:
                                              screenWidth * 0.05 * scaleFactor,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFBF1),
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
                          width: screenWidth * 0.9 * scaleFactor,
                          height: screenHeight * 0.06 * scaleFactor,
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
                                        setState(() => _isSubmitting = false);
                                      } else {
                                        _isSubmitting = false;
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              padding: EdgeInsets.zero,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16),
                              ),
                              backgroundColor: Colors.transparent,
                              shadowColor: Colors.transparent,
                              elevation: 0,
                            ),
                            child: Ink(
                              decoration: BoxDecoration(
                                color: const Color(0xFF2D2319),
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Center(
                                child: busy
                                    ? const SizedBox(
                                        width: 22,
                                        height: 22,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          color: Color(0xFFFFFBF1),
                                        ),
                                      )
                                    : Text(
                                        "Submit",
                                        style: GoogleFonts.outfit(
                                          fontSize:
                                              screenWidth * 0.05 * scaleFactor,
                                          fontWeight: FontWeight.w600,
                                          color: const Color(0xFFFFFBF1),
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
        ),
      ),
    );
  }
}
