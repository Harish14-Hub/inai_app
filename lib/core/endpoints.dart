import 'package:flutter/foundation.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Single source of truth for every backend endpoint.
/// Change a path here and the whole app picks it up — no screen hardcodes
/// an `/api/...` string. Server address comes from `.env`
/// (API_URL=http://<PC-IP>:4000); fallback is the emulator host alias.
class Endpoints {
  Endpoints._();

  static String get baseUrl =>
      dotenv.env['API_URL']?.trim().isNotEmpty == true
          ? dotenv.env['API_URL']!.trim().replaceAll(RegExp(r'/+$'), '')
          : kIsWeb
              ? 'http://localhost:4000'
              : 'http://10.0.2.2:4000';

  /// Optional Google web/server client id (needed for idToken on Android).
  static String? get googleServerClientId {
    final v = dotenv.env['GOOGLE_SERVER_CLIENT_ID']?.trim();
    return (v == null || v.isEmpty) ? null : v;
  }

  /// Web OAuth client id (Chrome). Falls back to server id — same Web
  /// client is normally used for both.
  static String? get googleWebClientId {
    final v = dotenv.env['GOOGLE_WEB_CLIENT_ID']?.trim();
    if (v != null && v.isNotEmpty) return v;
    return googleServerClientId;
  }

  // Auth
  static const String login = '/api/auth/login';
  static const String register = '/api/auth/register';
  static const String googleLogin = '/api/auth/google';
  static const String refresh = '/api/auth/refresh';
  static const String logout = '/api/auth/logout';
  static const String me = '/api/auth/me';
  static const String sendOtp = '/api/auth/send-otp';
  static const String verifyOtp = '/api/auth/verify-otp';
  static const String forgotPassword = '/api/auth/forgot-password';
  static const String verifyResetOtp = '/api/auth/verify-reset-otp';
  static const String resetPassword = '/api/auth/reset-password';

  /// Push token registration. Backend contract:
  /// POST {token, platform} with auth; DELETE {token} on logout.
  static const String fcmToken = '/api/auth/fcm-token';

  // Devices. Register is optional-auth: called on every app open and
  // resume (logged out too) so lastSeen stays fresh; when an auth
  // header is present the backend links the device to that user.
  // Unlink clears the user link on logout, keeping the device row.
  static const String deviceRegister = '/api/devices/register';
  static const String deviceUnlink = '/api/devices/unlink';

  // Business
  static const String business = '/api/business';
  static String businessById(Object? id) => '/api/business/$id';

  // Dashboard / analytics (owner + analytics plan feature)
  static const String dashboard = '/api/analytics/overview';
  static const String analyticsOverview = dashboard;
  static const String dashboardPdf = '/api/analytics/dashboard.pdf';

  // Appointments, visitors & passes
  static const String appointments = '/api/appointments';
  static const String appointmentsToday = '/api/appointments/today';
  static String appointment(Object? id) => '/api/appointments/$id';
  static String appointmentCancel(Object? id) =>
      '/api/appointments/$id/cancel';
  static String appointmentRemind(Object? id) =>
      '/api/appointments/$id/remind';
  static String appointmentNoShow(Object? id) =>
      '/api/appointments/$id/no-show';

  /// Visitors CSV = list endpoint with export=true (JSON, gated);
  /// app renders the CSV file. PDF is a binary endpoint.
  static const String visitorsExportCsv = appointments;
  static const String visitorsExportPdf =
      '/api/appointments/visitors/export.pdf';

  static String passByAppointment(Object? id) =>
      '/api/passes/appointment/$id';
  static String passShare(Object? id) => '/api/passes/appointment/$id/share';
  static String passSend(Object? id) => '/api/passes/appointment/$id/send';
  static String passQrPng(Object? id) => '/api/passes/appointment/$id/qr.png';
  static String passView(Object? code) => '/api/passes/view/$code';

  // Verification
  static const String verifyScan = '/api/verify/scan';
  static const String verifyLogs = '/api/verify/logs';

  // Daily To-Do (free for all plans)
  static const String todos = '/api/todos';
  static const String todosCalendar = '/api/todos/calendar';
  static const String todosTeam = '/api/todos/team';
  static const String todosExportCsv = '/api/todos/export';
  static const String todosExportPdf = '/api/todos/export.pdf';
  static String todo(Object? id) => '/api/todos/$id';
  static String todoItems(Object? id) => '/api/todos/$id/items';
  static String todoItem(Object? id, Object? itemId) =>
      '/api/todos/$id/items/$itemId';

  // Templates / business card
  static const String templates = '/api/templates';
  static const String templatesAvailable = '/api/templates/my/available';
  static const String templateSelect = '/api/templates/select';
  static const String templateSelectMine = '/api/templates/my/select';
  static const String templateDesign = '/api/templates/my/design';
  static const String templateCreateOwn = '/api/templates/my/templates';
  static String templateOwn(Object? id) => '/api/templates/my/templates/$id';
  static const String businessCard = '/api/templates/my/business-card';

  // Team
  static const String staff = '/api/staff';
  static String staffById(Object? id) => '/api/staff/$id';
  static String staffResetPassword(Object? id) =>
      '/api/staff/$id/reset-password';
  static String staffStatus(Object? id) => '/api/staff/$id/status';
  static const String staffChangePassword = '/api/staff/me/change-password';

  // Billing
  static const String billingSubscription = '/api/billing/subscription';
  static const String billingPlans = '/api/billing/plans';
  static const String billingHistory = '/api/billing/history';
  static const String billingCreateOrder = '/api/billing/create-order';
  static const String billingVerify = '/api/billing/verify';

  // Admin
  static const String adminDashboard = '/api/admin/dashboard';
  static const String adminDashboardPdf = '/api/admin/dashboard/export.pdf';
  static const String adminPlans = '/api/admin/plans';
  static String adminPlan(Object? id) => '/api/admin/plans/$id';
  static const String adminUsers = '/api/admin/users';
  static String adminUser(Object? id) => '/api/admin/users/$id';
  static String adminUserStatus(Object? id) => '/api/admin/users/$id/status';
  static const String adminTemplates = '/api/admin/templates';
  static String adminTemplate(Object? id) => '/api/admin/templates/$id';
  static const String adminSubscriptions = '/api/admin/payments/subscriptions';
  static const String adminPayments = '/api/admin/payments';
  static const String adminTodoInsights = '/api/admin/todo-insights';
  static const String adminTodoExportOptions =
      '/api/admin/todo-insights/export-options';
  static const String adminTodoExportCsv =
      '/api/admin/todo-insights/export.csv';
  static const String adminTodoExportPdf =
      '/api/admin/todo-insights/export.pdf';

  // Admin push notifications: GET history, POST send to an audience
  // (with scheduledAt ISO to schedule instead of sending now), POST
  // cancel a scheduled notification, POST test to the signed-in
  // admin's own device.
  static const String adminNotifications = '/api/admin/notifications';
  static String adminNotificationCancel(Object? id) =>
      '/api/admin/notifications/$id/cancel';
  static const String adminNotificationTest =
      '/api/admin/notifications/test';
  static const String adminNotificationDevices =
      '/api/admin/notifications/devices';

  // Admin push templates: GET list, POST create, PUT/PATCH update,
  // DELETE remove. Send payload: {title, body, audience, businessId,
  // businessIds, imageData, page, templateId}; audiences: all,
  // owners, team, business, businesses, logged_out.
  static const String adminNotificationTemplates =
      '/api/admin/notifications/templates';
  static String adminNotificationTemplate(Object? id) =>
      '/api/admin/notifications/templates/$id';
}
