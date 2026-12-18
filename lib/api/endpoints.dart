import 'package:flutter_dotenv/flutter_dotenv.dart';

class Endpoints {
  static String get baseUrl {
    if (!dotenv.isInitialized) return '';
    final raw = dotenv.env['API_BASE_URL']?.trim() ?? '';
    return raw.endsWith('/') ? raw.substring(0, raw.length - 1) : raw;
  }

  static String get signup => '$baseUrl/register';
  static String get login => '$baseUrl/login';
  static String get loginStatus => '$baseUrl/login-status';
  static String get sendOtp => '$baseUrl/otp/send-otp';
  static String get verifyOtp => '$baseUrl/otp/verify-otp';
  static String get deleteAccount => '$baseUrl/account/delete';

  static String get storeFcmToken => '$baseUrl/fcm/store-fcm-token';
  static String get updateFcmToken => '$baseUrl/fcm/update-fcm-token';

  static String get uploadProfilePhoto => '$baseUrl/profile/upload-profile';
  static String get updateProfilePhoto => '$baseUrl/profile/update-profile';
  static String get getProfilePhoto => '$baseUrl/profile/get-photo';
  static String get getUserCompleteInfo => '$baseUrl/get-complete-info';

  static String get raiseUserQuery => '$baseUrl/query/raise-query';
  static String get getUserQuery => '$baseUrl/query/get-query';
  static String get markResolvedQuery => '$baseUrl/query/resolved';
  static String get updateQueryRemarks => '$baseUrl/query/update/remarks';

  static String get getAllQuestions => '$baseUrl/question/get';
  static String get searchQuestions => '$baseUrl/question/search-questions';
  static String get createQuestion => '$baseUrl/question/create';
  static String get deleteQuestion => '$baseUrl/question/delete-question';

  static String addAnswer(String questionId) =>
      '$baseUrl/question/add/${Uri.encodeComponent(questionId)}/answer';

  static String get addComments => '$baseUrl/question/comment/add';
  static String get getComments => '$baseUrl/question/comment/get';
  static String get deleteComment => '$baseUrl/question/comment/delete-comment';
  static String getCommentsCount(String questionId) =>
      '$baseUrl/question/comment/get/${Uri.encodeComponent(questionId)}/count';

  static String get sendTopicNotifications =>
      '$baseUrl/notifications/send-topic-notification';

  static String getNotifications(String role) =>
      '$baseUrl/notifications/get-notification/v2/${Uri.encodeComponent(role)}';

  static String get lastSeenNotification => '$baseUrl/notifications/last-seen';
  static String get markNotificationSeen => '$baseUrl/notifications/mark-seen';

  static String get adminLastSeenNotification =>
      '$baseUrl/notifications/admin/last-seen';

  static String get adminMarkNotification =>
      '$baseUrl/notifications/admin/mark-seen';

  static String getNotificationHistory(String userId) =>
      '$baseUrl/notifications/history/${Uri.encodeComponent(userId)}';

  static String get scheduleNotification => '$baseUrl/notifications/schedule';

  static String get getWeeklyClientsCount => '$baseUrl/clients/week-count';

  static String clientRemarks(String phone) =>
      '$baseUrl/clients/remarks?phone=${Uri.encodeQueryComponent(phone.trim())}';

  static String checkServiceType(String phone) =>
      '$baseUrl/clients/check-service-type?phone=${Uri.encodeQueryComponent(phone.trim())}';

  static String get sendNotificationToAllAdvocates =>
      '$baseUrl/notification/advocate/send';

  static String get submitFeedback => '$baseUrl/feedback/submit';
  static String get fileDispute => '$baseUrl/file-dispute';

  static String getLeadByPhone(String? phone) {
    final cleaned = phone?.trim() ?? '';
    return '$baseUrl/leads/${Uri.encodeComponent(cleaned)}';
  }

  static String get updateUserData => '$baseUrl/leads/update';
  static String get getTeamMembers => '$baseUrl/team/data';

  static String fetchAmaLeads(
    String name,
    int limit,
    String? cursorId, {
    String? search,
  }) {
    final params = <String, String>{'name': name, 'limit': limit.toString()};

    if (cursorId != null && cursorId.isNotEmpty) params['cursorId'] = cursorId;
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final query = Uri(queryParameters: params).query;
    return '$baseUrl/ama-leads?$query';
  }

  static String fetchAmaLeadsAdmin(
    int limit,
    String? cursorId, {
    String? search,
  }) {
    final params = <String, String>{'role': 'admin', 'limit': limit.toString()};
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    if (cursorId != null && cursorId.isNotEmpty) {
      params['cursorId'] = cursorId;
    }

    final query = Uri(queryParameters: params).query;
    return '$baseUrl/ama-leads/admin?$query';
  }

  static String fetchBillCutLeads(
    String name,
    int limit,
    String? cursorId, {
    String? search,
  }) {
    final params = <String, String>{'name': name, 'limit': limit.toString()};

    if (cursorId != null && cursorId.isNotEmpty) params['cursorId'] = cursorId;
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }

    final query = Uri(queryParameters: params).query;
    return '$baseUrl/billCut-leads?$query';
  }

  static String fetchBillCutLeadsAdmin(
    int limit,
    String? cursorId, {
    String? search,
  }) {
    final params = <String, String>{'role': 'admin', 'limit': limit.toString()};
    if (search != null && search.trim().isNotEmpty) {
      params['search'] = search.trim();
    }
    if (cursorId != null && cursorId.isNotEmpty) {
      params['cursorId'] = cursorId;
    }

    final query = Uri(queryParameters: params).query;
    return '$baseUrl/billCut-leads/admin?$query';
  }
}
