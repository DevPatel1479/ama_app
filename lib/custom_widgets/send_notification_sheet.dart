// 🔹 Imports remain same
import 'package:ama_legal_solutions/custom_messages_widgets/custom_flushbar_message.dart';
import 'package:ama_legal_solutions/provider/notifications/notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/scheduled_notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/weekly_client_count_provider.dart';
import 'package:ama_legal_solutions/provider/theme/theme_provider.dart';
import 'package:ama_legal_solutions/screens/roles/user/home_sections/home_style.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:provider/provider.dart';

class SendNotificationSheet extends StatefulWidget {
  final String userId;

  const SendNotificationSheet({super.key, required this.userId});

  @override
  State<SendNotificationSheet> createState() => _SendNotificationSheetState();
}

class _SendNotificationSheetState extends State<SendNotificationSheet> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _bodyController = TextEditingController();

  bool allClients = false;
  bool allAdvocates = false;
  bool allUsers = false;
  bool allLegalExperts = false;
  bool _isSubmitting = false;

  // Weekly switch and selection
  bool weeklyNotification = false;
  Map<String, bool> selectedWeeks = {
    'first_week': false,
    'second_week': false,
    'third_week': false,
    'fourth_week': false,
  };

  bool scheduleNotification = false;
  DateTime? scheduledDate;
  TimeOfDay? scheduledTime;
  bool isSchedulePage = false;
  bool scheduledAllClients = false;
  bool scheduledAllAdvocates = false;
  bool scheduledAllUsers = false;
  bool scheduledAllLegalExperts = false;

  @override
  void dispose() {
    _titleController.dispose();
    _bodyController.dispose();
    super.dispose();
  }

  void _safePop() {
    if (!mounted) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final route = ModalRoute.of(context);
    if (route != null && route.isCurrent && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  static const Color _btnInk = Color(0xFF1E160F);
  static const Color _headerInk = Color(0xFFFFFBF1);

  Widget _buildThemedSwitch({
    required bool value,
    required ValueChanged<bool> onChanged,
    required HomePalette p,
  }) {
    return Switch(
      value: value,
      onChanged: onChanged,
      thumbColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return HomePalette.espresso;
        }
        return HomePalette.softGold;
      }),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return HomePalette.softGold;
        }
        return HomePalette.espresso;
      }),
      trackOutlineColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) {
          return HomePalette.espresso;
        }
        return HomePalette.softGold.withValues(alpha: 0.65);
      }),
      trackOutlineWidth: const WidgetStatePropertyAll(1.2),
    );
  }

  ButtonStyle _primaryGoldButtonStyle(HomePalette p) {
    return ElevatedButton.styleFrom(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      backgroundColor: HomePalette.softGold,
      foregroundColor: _btnInk,
      disabledBackgroundColor: HomePalette.softGold,
      disabledForegroundColor: _btnInk,
      elevation: 0,
      side: BorderSide(
        color: p.isDark
            ? HomePalette.softGold
            : HomePalette.espresso.withValues(alpha: 0.22),
        width: 1,
      ),
    );
  }

  ButtonStyle _pickerGoldButtonStyle(HomePalette p, {required bool selected}) {
    return ElevatedButton.styleFrom(
      backgroundColor: selected ? HomePalette.softGold : HomePalette.espresso,
      foregroundColor: selected ? _btnInk : HomePalette.softGold,
      elevation: 0,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      side: BorderSide(
        color: selected
            ? HomePalette.espresso.withValues(alpha: 0.25)
            : HomePalette.softGold.withValues(alpha: 0.55),
        width: 1.2,
      ),
    );
  }

  ThemeData _pickerTheme(BuildContext context, HomePalette p) {
    final base = Theme.of(context);
    final scheme = p.isDark
        ? ColorScheme.dark(
            primary: HomePalette.softGold,
            onPrimary: _btnInk,
            surface: p.surface,
            onSurface: p.textPrimary,
          )
        : ColorScheme.light(
            primary: HomePalette.espresso,
            onPrimary: HomePalette.softGold,
            secondary: HomePalette.softGold,
            onSecondary: _btnInk,
            surface: p.surface,
            onSurface: p.textPrimary,
          );
    return base.copyWith(
      colorScheme: scheme,
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.isDark
              ? HomePalette.softGold
              : HomePalette.espresso,
        ),
      ),
    );
  }

  BorderSide _checkboxBorderSide(HomePalette p) => BorderSide(
    color: p.isDark ? HomePalette.softGold : HomePalette.espresso,
    width: 1.6,
  );

  String? _validateMainForm() {
    if (_titleController.text.trim().isEmpty) {
      return "Please enter a notification title";
    }
    if (_bodyController.text.trim().isEmpty) {
      return "Please enter a notification message";
    }
    if (weeklyNotification) {
      if (!selectedWeeks.containsValue(true)) {
        return "Please select at least one week";
      }
    } else if (!allClients && !allAdvocates && !allUsers && !allLegalExperts) {
      return "Please select at least one role";
    }
    return null;
  }

  String? _validateScheduleForm() {
    if (_titleController.text.trim().isEmpty) {
      return "Please enter a notification title";
    }
    if (_bodyController.text.trim().isEmpty) {
      return "Please enter a notification message";
    }
    if (!scheduledAllClients &&
        !scheduledAllAdvocates &&
        !scheduledAllUsers &&
        !scheduledAllLegalExperts) {
      return "Please select at least one role";
    }
    if (scheduledDate == null) {
      return "Please select a date";
    }
    if (scheduledTime == null) {
      return "Please select a time";
    }
    final localDateTime = DateTime(
      scheduledDate!.year,
      scheduledDate!.month,
      scheduledDate!.day,
      scheduledTime!.hour,
      scheduledTime!.minute,
    );
    if (!localDateTime.isAfter(DateTime.now())) {
      return "Please select a future date and time";
    }
    return null;
  }

  Widget _buildSheetHeader({
    required String title,
    required double screenWidth,
    required double screenHeight,
    required VoidCallback onBack,
    Widget? trailing,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: HomePalette.espresso,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        border: Border(
          bottom: BorderSide(
            color: HomePalette.softGold.withValues(alpha: 0.45),
            width: 1.2,
          ),
        ),
      ),
      padding: EdgeInsets.symmetric(
        horizontal: 8,
        vertical: screenHeight * 0.016,
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            padding: EdgeInsets.zero,
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: HomePalette.softGold,
              size: 20,
            ),
            onPressed: onBack,
            splashRadius: 24,
          ),
          Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: GoogleFonts.outfit(
                  color: _headerInk,
                  fontWeight: FontWeight.w600,
                  fontSize: screenWidth * 0.05 * 0.85,
                ),
              ),
              const SizedBox(height: 3),
              Container(
                width: 28,
                height: 2.2,
                decoration: BoxDecoration(
                  color: HomePalette.softGold,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
          trailing ?? const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget buildMainPage(
    double screenWidth,
    double screenHeight,
    NotificationProvider notificationProvider,
    WeeklyClientCountProvider weeklyProvider,
    Map<String, int> counts,
    ScrollController scrollController,
    HomePalette p,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? p.surface : p.canvas,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        border: Border(
          top: BorderSide(
            color: HomePalette.softGold.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      child: Column(
        children: [
          // 🔹 Header
          _buildSheetHeader(
            title: "Send Notification",
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            onBack: () => Navigator.pop(context),
          ),

          Expanded(
            child: SingleChildScrollView(
              controller: scrollController,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04 * 0.85,
                  vertical: screenHeight * 0.01,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title
                    Text(
                      "Notification Title",
                      style: GoogleFonts.outfit(
                        fontSize: screenWidth * 0.045 * 0.85,
                        fontWeight: FontWeight.w500,
                        color: p.textPrimary,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    buildGradientInput(
                      controller: _titleController,
                      hintText: "Enter Title...",
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                      p: p,
                    ),
                    SizedBox(height: screenHeight * 0.03),

                    // Body
                    Text(
                      "Notification Body",
                      style: GoogleFonts.outfit(
                        fontSize: screenWidth * 0.045 * 0.85,
                        fontWeight: FontWeight.w500,
                        color: p.textPrimary,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    buildGradientInput(
                      controller: _bodyController,
                      hintText: "Enter Message...",
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                      p: p,
                      maxLines: 5,
                    ),
                    SizedBox(height: screenHeight * 0.03),

                    // 🔹 Weekly Notification Switch
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Send Weekly Client Notification",
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.045 * 0.85,
                            color: p.textPrimary,
                          ),
                        ),
                        _buildThemedSwitch(
                          value: weeklyNotification,
                          p: p,
                          onChanged: (val) async {
                            // Toggle local state immediately for UI responsiveness
                            setState(() => weeklyNotification = val);

                            // If turned ON -> fetch counts and show loader
                            if (val) {
                              final weeklyProv =
                                  Provider.of<WeeklyClientCountProvider>(
                                    context,
                                    listen: false,
                                  );
                              await weeklyProv.fetchWeeklyClientCount();
                              if (!mounted) return;
                              if (weeklyProv.error != null) {
                                showCustomMessage(
                                  context,
                                  weeklyProv.error!,
                                  true,
                                );
                              }
                            } else {
                              // If turned OFF -> clear selected weeks
                              setState(() {
                                selectedWeeks = {
                                  'first_week': false,
                                  'second_week': false,
                                  'third_week': false,
                                  'fourth_week': false,
                                };
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          "Schedule Notification",
                          style: GoogleFonts.outfit(
                            fontSize: screenWidth * 0.045 * 0.85,
                            color: p.textPrimary,
                          ),
                        ),
                        _buildThemedSwitch(
                          value: scheduleNotification,
                          p: p,
                          onChanged: (val) {
                            if (val) {
                              // User toggled ON → move to schedule page
                              setState(() {
                                scheduleNotification = true;
                                isSchedulePage = true;
                              });
                            } else {
                              // If user toggles OFF, just reset
                              setState(() {
                                scheduleNotification = false;
                                isSchedulePage = false;
                              });
                            }
                          },
                        ),
                      ],
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    // Weekly checkboxes or loader
                    if (weeklyNotification)
                      weeklyProvider.loading
                          ? const Center(
                              child: CircularProgressIndicator(
                                color: HomePalette.softGold,
                              ),
                            )
                          : weeklyProvider.error != null
                          ? Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      weeklyProvider.error!,
                                      style: GoogleFonts.outfit(
                                        color: Colors.redAccent,
                                        fontSize: 13,
                                      ),
                                    ),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        weeklyProvider.fetchWeeklyClientCount(),
                                    child: Text(
                                      "Retry",
                                      style: GoogleFonts.outfit(
                                        color: HomePalette.softGold,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : Column(
                              children: selectedWeeks.keys.map((weekKey) {
                                final count = counts[weekKey] ?? 0;
                                // formatted label e.g. "First Week (10)" — you can change text if needed
                                final label = "$weekKey ($count)";
                                return CheckboxListTile(
                                  activeColor: HomePalette.softGold,
                                  checkColor: p.heroBtnInk,
                                  side: _checkboxBorderSide(p),
                                  checkboxShape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  title: Text(
                                    label,
                                    style: GoogleFonts.outfit(
                                      color: p.textPrimary,
                                      fontSize: screenWidth * 0.04 * 0.85,
                                    ),
                                  ),
                                  value: selectedWeeks[weekKey],
                                  onChanged: (val) {
                                    setState(() {
                                      selectedWeeks[weekKey] = val ?? false;
                                    });
                                  },
                                );
                              }).toList(),
                            ),

                    // 🔹 Role Selection (only when switch is OFF)
                    if (!weeklyNotification) ...[
                      Text(
                        "Select Role",
                        style: GoogleFonts.outfit(
                          fontSize: screenWidth * 0.045 * 0.85,
                          fontWeight: FontWeight.w500,
                          color: p.textPrimary,
                        ),
                      ),
                      CheckboxListTile(
                        activeColor: HomePalette.softGold,
                        checkColor: p.heroBtnInk,
                        side: _checkboxBorderSide(p),
                        checkboxShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        title: Text(
                          "All Clients",
                          style: GoogleFonts.outfit(
                            color: p.textPrimary,
                            fontSize: screenWidth * 0.04 * 0.85,
                          ),
                        ),
                        value: allClients,
                        onChanged: (val) =>
                            setState(() => allClients = val ?? false),
                      ),
                      CheckboxListTile(
                        activeColor: HomePalette.softGold,
                        checkColor: p.heroBtnInk,
                        side: _checkboxBorderSide(p),
                        checkboxShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        title: Text(
                          "All Advocates",
                          style: GoogleFonts.outfit(
                            color: p.textPrimary,
                            fontSize: screenWidth * 0.04 * 0.85,
                          ),
                        ),
                        value: allAdvocates,
                        onChanged: (val) =>
                            setState(() => allAdvocates = val ?? false),
                      ),
                      CheckboxListTile(
                        activeColor: HomePalette.softGold,
                        checkColor: p.heroBtnInk,
                        side: _checkboxBorderSide(p),
                        checkboxShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        title: Text(
                          "All Users",
                          style: GoogleFonts.outfit(
                            color: p.textPrimary,
                            fontSize: screenWidth * 0.04 * 0.85,
                          ),
                        ),
                        value: allUsers,
                        onChanged: (val) =>
                            setState(() => allUsers = val ?? false),
                      ),
                      CheckboxListTile(
                        activeColor: HomePalette.softGold,
                        checkColor: p.heroBtnInk,
                        side: _checkboxBorderSide(p),
                        checkboxShape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(5),
                        ),
                        title: Text(
                          "All Legal Experts",
                          style: GoogleFonts.outfit(
                            color: p.textPrimary,
                            fontSize: screenWidth * 0.04 * 0.85,
                          ),
                        ),
                        value: allLegalExperts,
                        onChanged: (val) =>
                            setState(() => allLegalExperts = val ?? false),
                      ),
                    ],

                    SizedBox(height: screenHeight * 0.02),

                    // Submit Button
                    Center(
                      child: SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed:
                              (_isSubmitting || notificationProvider.isLoading)
                              ? null
                              : () async {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  final error = _validateMainForm();
                                  if (error != null) {
                                    showCustomMessage(context, error, true);
                                    return;
                                  }

                                  setState(() => _isSubmitting = true);
                                  bool success = false;
                                  try {
                                    if (weeklyNotification) {
                                      final selectedTopics = selectedWeeks
                                          .entries
                                          .where((e) => e.value)
                                          .map((e) => e.key)
                                          .toList();

                                      if (selectedTopics.isEmpty) return;

                                      success = await notificationProvider
                                          .sendNotification(
                                            context: context,
                                            userId: widget.userId,
                                            topic: "",
                                            title: _titleController.text.trim(),
                                            body: _bodyController.text.trim(),
                                            topics: selectedTopics,
                                            sendWeekly: true,
                                          );
                                    } else {
                                      final selectedTopics = <String>[];
                                      if (allClients) {
                                        selectedTopics.add("all_clients");
                                      }
                                      if (allAdvocates) {
                                        selectedTopics.add("all_advocates");
                                      }
                                      if (allUsers) {
                                        selectedTopics.add("all_users");
                                      }
                                      if (allLegalExperts) {
                                        selectedTopics.add("all_legal_experts");
                                      }

                                      success = await notificationProvider
                                          .sendNotification(
                                            context: context,
                                            userId: widget.userId,
                                            topic: "",
                                            title: _titleController.text.trim(),
                                            body: _bodyController.text.trim(),
                                            topics: selectedTopics,
                                          );
                                    }
                                  } finally {
                                    if (mounted) {
                                      setState(() => _isSubmitting = false);
                                    }
                                  }

                                  if (success && mounted) {
                                    _safePop();
                                  }
                                },
                          style: _primaryGoldButtonStyle(p),
                          child:
                              (_isSubmitting || notificationProvider.isLoading)
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    color: _btnInk,
                                    strokeWidth: 2.2,
                                  ),
                                )
                              : Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      "Send Notification",
                                      style: GoogleFonts.outfit(
                                        fontSize: 15.5,
                                        fontWeight: FontWeight.w600,
                                        color: _btnInk,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    const Icon(
                                      Icons.arrow_forward_rounded,
                                      size: 18,
                                      color: _btnInk,
                                    ),
                                  ],
                                ),
                        ),
                      ),
                    ),
                    SizedBox(
                      height:
                          MediaQuery.of(context).padding.bottom +
                          screenHeight * 0.04,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget buildScheduledRoleCheckboxes(HomePalette p) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "Select Role",
          style: GoogleFonts.outfit(
            color: p.textPrimary,
            fontWeight: FontWeight.w500,
          ),
        ),
        CheckboxListTile(
          activeColor: HomePalette.softGold,
          checkColor: p.heroBtnInk,
          side: _checkboxBorderSide(p),
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          title: Text(
            "All Clients",
            style: GoogleFonts.outfit(color: p.textPrimary),
          ),
          value: scheduledAllClients,
          onChanged: (val) =>
              setState(() => scheduledAllClients = val ?? false),
        ),
        CheckboxListTile(
          activeColor: HomePalette.softGold,
          checkColor: p.heroBtnInk,
          side: _checkboxBorderSide(p),
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          title: Text(
            "All Advocates",
            style: GoogleFonts.outfit(color: p.textPrimary),
          ),
          value: scheduledAllAdvocates,
          onChanged: (val) =>
              setState(() => scheduledAllAdvocates = val ?? false),
        ),
        CheckboxListTile(
          activeColor: HomePalette.softGold,
          checkColor: p.heroBtnInk,
          side: _checkboxBorderSide(p),
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          title: Text(
            "All Users",
            style: GoogleFonts.outfit(color: p.textPrimary),
          ),
          value: scheduledAllUsers,
          onChanged: (val) => setState(() => scheduledAllUsers = val ?? false),
        ),
        CheckboxListTile(
          activeColor: HomePalette.softGold,
          checkColor: p.heroBtnInk,
          side: _checkboxBorderSide(p),
          checkboxShape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(5),
          ),
          title: Text(
            "All Legal Experts",
            style: GoogleFonts.outfit(color: p.textPrimary),
          ),
          value: scheduledAllLegalExperts,
          onChanged: (val) =>
              setState(() => scheduledAllLegalExperts = val ?? false),
        ),
      ],
    );
  }

  Widget buildSchedulePage(
    double screenWidth,
    double screenHeight,
    ScrollController scrollController,
    HomePalette p,
  ) {
    return Container(
      decoration: BoxDecoration(
        color: p.isDark ? p.surface : p.canvas,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(25)),
        border: Border(
          top: BorderSide(
            color: HomePalette.softGold.withValues(alpha: 0.45),
            width: 1,
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header with Back and Close
          _buildSheetHeader(
            title: "Schedule Notification",
            screenWidth: screenWidth,
            screenHeight: screenHeight,
            onBack: () => setState(() {
              isSchedulePage = false;
              scheduleNotification = false;
            }),
            trailing: IconButton(
              onPressed: () => Navigator.pop(context),
              icon: const Icon(
                Icons.close_rounded,
                color: HomePalette.softGold,
              ),
            ),
          ),

          SizedBox(height: screenHeight * 0.015),

          Expanded(
            child: SingleChildScrollView(
              controller: scrollController,
              child: Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: screenWidth * 0.04 * 0.85,
                  vertical: screenHeight * 0.01,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Title & Body inputs (same as main page)
                    Text(
                      "Notification Title",
                      style: GoogleFonts.outfit(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    buildGradientInput(
                      controller: _titleController,
                      hintText: "Enter Title...",
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                      p: p,
                    ),
                    SizedBox(height: screenHeight * 0.02),

                    Text(
                      "Notification Body",
                      style: GoogleFonts.outfit(
                        color: p.textPrimary,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: screenHeight * 0.01),
                    buildGradientInput(
                      controller: _bodyController,
                      hintText: "Enter Message...",
                      screenWidth: screenWidth,
                      screenHeight: screenHeight,
                      p: p,
                      maxLines: 5,
                    ),
                    SizedBox(height: screenHeight * 0.03),

                    // Role selection for schedule notification
                    buildScheduledRoleCheckboxes(p),

                    SizedBox(height: screenHeight * 0.02),

                    Row(
                      children: [
                        Expanded(
                          child: ElevatedButton.icon(
                            style: _pickerGoldButtonStyle(
                              p,
                              selected: scheduledDate != null,
                            ),
                            onPressed: () async {
                              final today = DateTime.now();
                              final picked = await showDatePicker(
                                context: context,
                                initialDate: scheduledDate ?? today,
                                firstDate: today,
                                lastDate: DateTime(today.year + 5),
                                builder: (ctx, child) => Theme(
                                  data: _pickerTheme(ctx, p),
                                  child: child!,
                                ),
                              );
                              if (picked != null && mounted) {
                                setState(() => scheduledDate = picked);
                              }
                            },
                            icon: const Icon(
                              Icons.calendar_today_rounded,
                              size: 16,
                            ),
                            label: Text(
                              scheduledDate == null
                                  ? "Select Date"
                                  : "${scheduledDate!.day}-${scheduledDate!.month}-${scheduledDate!.year}",
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        // Time picker
                        Expanded(
                          child: ElevatedButton.icon(
                            style: _pickerGoldButtonStyle(
                              p,
                              selected: scheduledTime != null,
                            ),
                            onPressed: () async {
                              final picked = await showTimePicker(
                                context: context,
                                initialTime: scheduledTime ?? TimeOfDay.now(),
                                builder: (ctx, child) => Theme(
                                  data: _pickerTheme(ctx, p),
                                  child: child!,
                                ),
                              );
                              if (picked != null && mounted) {
                                setState(() => scheduledTime = picked);
                              }
                            },
                            icon: const Icon(
                              Icons.access_time_rounded,
                              size: 16,
                            ),
                            label: Text(
                              scheduledTime == null
                                  ? "Select Time"
                                  : scheduledTime!.format(context),
                              style: GoogleFonts.outfit(
                                fontWeight: FontWeight.w600,
                                fontSize: 13.5,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    // Date picker
                    SizedBox(height: screenHeight * 0.03),
                    Consumer<ScheduledNotificationProvider>(
                      builder: (context, provider, _) {
                        final isLoading =
                            _isSubmitting ||
                            provider.status == ApiStatus.loading;

                        return Center(
                          child: SizedBox(
                            width: double.infinity,
                            height: 50,
                            child: ElevatedButton(
                              onPressed: isLoading
                                  ? null
                                  : () async {
                                      FocusManager.instance.primaryFocus
                                          ?.unfocus();
                                      final error = _validateScheduleForm();
                                      if (error != null) {
                                        showCustomMessage(context, error, true);
                                        return;
                                      }

                                      final selectedTopics = <String>[];
                                      if (scheduledAllClients) {
                                        selectedTopics.add("all_clients");
                                      }
                                      if (scheduledAllAdvocates) {
                                        selectedTopics.add("all_advocates");
                                      }
                                      if (scheduledAllUsers) {
                                        selectedTopics.add("all_users");
                                      }
                                      if (scheduledAllLegalExperts) {
                                        selectedTopics.add("all_legal_experts");
                                      }
                                      final localDateTime = DateTime(
                                        scheduledDate!.year,
                                        scheduledDate!.month,
                                        scheduledDate!.day,
                                        scheduledTime!.hour,
                                        scheduledTime!.minute,
                                      );

                                      final utcDateTime = localDateTime.toUtc();
                                      setState(() => _isSubmitting = true);
                                      bool success = false;
                                      try {
                                        success = await provider
                                            .createScheduledNotification(
                                              userId: widget.userId,
                                              topics: selectedTopics,
                                              title: _titleController.text
                                                  .trim(),
                                              body: _bodyController.text.trim(),
                                              scheduledAtUtc: utcDateTime
                                                  .toIso8601String(),
                                            );
                                      } finally {
                                        if (mounted) {
                                          setState(() => _isSubmitting = false);
                                        }
                                      }

                                      if (!context.mounted) return;

                                      if (success) {
                                        showCustomMessage(
                                          context,
                                          "Notification scheduled successfully",
                                          false,
                                        );

                                        provider.reset();
                                        _titleController.clear();
                                        _bodyController.clear();
                                        setState(() {
                                          scheduledDate = null;
                                          scheduledTime = null;
                                        });
                                        _safePop();
                                      } else {
                                        showCustomMessage(
                                          context,
                                          provider.errorMessage ??
                                              "Failed to schedule notification",
                                          true,
                                        );
                                      }
                                    },
                              style: _primaryGoldButtonStyle(p),
                              child: isLoading
                                  ? const SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                        color: _btnInk,
                                      ),
                                    )
                                  : Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.center,
                                      children: [
                                        Text(
                                          "Schedule Notification",
                                          style: GoogleFonts.outfit(
                                            fontSize: 15.5,
                                            fontWeight: FontWeight.w600,
                                            color: _btnInk,
                                          ),
                                        ),
                                        const SizedBox(width: 6),
                                        const Icon(
                                          Icons.arrow_forward_rounded,
                                          size: 18,
                                          color: _btnInk,
                                        ),
                                      ],
                                    ),
                            ),
                          ),
                        );
                      },
                    ),
                    SizedBox(
                      height:
                          MediaQuery.of(context).padding.bottom +
                          screenHeight * 0.04,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isDark = context.watch<ThemeProvider>().isDarkMode;
    final p = HomePalette(isDark);
    const scaleFactor = 0.70;
    final screenWidth = MediaQuery.of(context).size.width;
    final screenHeight = MediaQuery.of(context).size.height * scaleFactor;
    final notificationProvider = Provider.of<NotificationProvider>(context);
    // We listen to the weekly provider so UI updates when loading/data changes.
    final weeklyProvider = Provider.of<WeeklyClientCountProvider>(context);

    // Build a safe counts map from provider (avoids toJson usage)
    final counts = {
      'first_week':
          weeklyProvider.weeklyClientCount?.totalClientsByWeek.firstWeek ?? 0,
      'second_week':
          weeklyProvider.weeklyClientCount?.totalClientsByWeek.secondWeek ?? 0,
      'third_week':
          weeklyProvider.weeklyClientCount?.totalClientsByWeek.thirdWeek ?? 0,
      'fourth_week':
          weeklyProvider.weeklyClientCount?.totalClientsByWeek.fourthWeek ?? 0,
    };

    return DraggableScrollableSheet(
      initialChildSize: 0.85,
      minChildSize: 0.5,
      maxChildSize: 0.95,
      expand: false,
      builder: (context, scrollController) {
        return isSchedulePage
            ? buildSchedulePage(screenWidth, screenHeight, scrollController, p)
            : buildMainPage(
                screenWidth,
                screenHeight,
                notificationProvider,
                weeklyProvider,
                counts,
                scrollController,
                p,
              );
      },
    );
  }

  Widget buildGradientInput({
    required TextEditingController controller,
    required String hintText,
    required double screenWidth,
    required double screenHeight,
    required HomePalette p,
    Function(String)? onChanged,
    int maxLines = 1,
  }) {
    return SizedBox(
      width: screenWidth * 0.92,
      child: TextField(
        controller: controller,
        textInputAction: TextInputAction.done,
        onChanged: onChanged,
        maxLines: maxLines,
        cursorColor: HomePalette.softGold,
        style: GoogleFonts.outfit(
          fontSize: screenWidth * 0.04 * 0.85,
          fontWeight: FontWeight.w400,
          color: p.textPrimary,
        ),
        decoration: InputDecoration(
          filled: true,
          fillColor: p.isDark ? p.surfaceAlt : p.surface,
          hintText: hintText,
          hintStyle: GoogleFonts.outfit(
            fontSize: screenWidth * 0.04 * 0.85,
            fontWeight: FontWeight.w400,
            color: p.textMuted,
          ),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: p.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: BorderSide(color: p.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(
              color: HomePalette.softGold,
              width: 1.5,
            ),
          ),
          contentPadding: EdgeInsets.symmetric(
            horizontal: screenWidth * 0.04 * 0.85,
            vertical: screenHeight * 0.015,
          ),
        ),
      ),
    );
  }
}
