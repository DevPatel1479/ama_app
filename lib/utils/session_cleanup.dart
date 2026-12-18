import 'package:ama_legal_solutions/provider/ama/ama_leads_provider.dart';
import 'package:ama_legal_solutions/provider/ama/answer_provider.dart';
import 'package:ama_legal_solutions/provider/ama/comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_comment_provider.dart';
import 'package:ama_legal_solutions/provider/ama/delete_question_provider.dart';
import 'package:ama_legal_solutions/provider/ama/question_provider.dart';
import 'package:ama_legal_solutions/provider/billcut/billcut_leads_provider.dart';
import 'package:ama_legal_solutions/provider/client/check_service_type_provider.dart';
import 'package:ama_legal_solutions/provider/client/remarks_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/notification_history_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/scheduled_notification_provider.dart';
import 'package:ama_legal_solutions/provider/notifications/weekly_client_count_provider.dart';
import 'package:ama_legal_solutions/provider/profile/profile_photo_provider.dart';
import 'package:ama_legal_solutions/provider/profile/user_info_provider.dart';
import 'package:ama_legal_solutions/provider/raise_query/query_provider.dart';
import 'package:ama_legal_solutions/provider/resolve_query/query_remarks_provider.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

/// Resets all user-scoped in-memory providers on logout so zero PII,
/// KYC details, bank accounts, CRM leads, queries, or avatars bleed across
/// accounts on the same device.
void resetUserSessionProviders(BuildContext context) {
  if (!context.mounted) return;
  void safeReset<T>(void Function(T provider) action) {
    try {
      action(Provider.of<T>(context, listen: false));
    } catch (_) {
      // Provider may not be mounted in isolated widget tests
    }
  }

  safeReset<UserInfoProvider>((p) => p.clear());
  safeReset<ProfileProvider>((p) => p.clear());
  safeReset<QueryProvider>((p) => p.clearAllCaches());
  safeReset<QueryRemarksProvider>((p) => p.resetState());
  safeReset<RemarksProvider>((p) => p.clear());
  safeReset<CheckServiceTypeProvider>((p) => p.clear());
  safeReset<AmaLeadsProvider>((p) => p.reset());
  safeReset<BillCutLeadsProvider>((p) => p.reset());
  safeReset<NotificationProvider>((p) => p.clearNotifications());
  safeReset<NotificationHistoryProvider>(
    (p) => p.reset(keepLastOpened: false, setLoading: false),
  );
  safeReset<ScheduledNotificationProvider>((p) => p.reset());
  safeReset<WeeklyClientCountProvider>((p) => p.clear());
  safeReset<QuestionProvider>((p) => p.clearAll());
  safeReset<CommentProvider>((p) => p.clear());
  safeReset<AnswerProvider>((p) => p.clearAnswer());
  safeReset<DeleteQuestionProvider>((p) => p.clear());
  safeReset<DeleteCommentProvider>((p) => p.clear());
}
