import 'api_client.dart';
import 'push_service.dart';
import 'endpoints.dart';

class PlanFeatures {
  const PlanFeatures({
    this.analytics = false,
    this.customBranding = false,
    this.reminders = false,
    this.exportCsv = false,
    this.visitorHistory = false,
    this.noShowTracking = false,
    this.whatsappShare = false,
    this.prioritySupport = false,
  });

  final bool analytics;
  final bool customBranding;
  final bool reminders;
  final bool exportCsv;
  final bool visitorHistory;
  final bool noShowTracking;
  final bool whatsappShare;
  final bool prioritySupport;

  factory PlanFeatures.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const PlanFeatures();
    bool read(String key, String alt) =>
        json[key] == true || json[alt] == true;
    return PlanFeatures(
      analytics: read('analytics', 'hasAnalytics'),
      customBranding: read('customBranding', 'hasCustomBranding'),
      reminders: read('reminders', 'hasReminders'),
      exportCsv: read('exportCsv', 'hasExportCsv'),
      visitorHistory: read('visitorHistory', 'hasVisitorHistory'),
      noShowTracking: read('noShowTracking', 'hasNoShowTracking'),
      whatsappShare: read('whatsappShare', 'hasWhatsappShare'),
      prioritySupport: read('prioritySupport', 'hasPrioritySupport'),
    );
  }
}

class SessionUser {
  const SessionUser({
    required this.id,
    required this.name,
    this.email,
    this.phone,
    this.username,
    required this.role,
    this.businessId,
    this.businessName,
    this.planCode,
    this.planName,
    this.features = const PlanFeatures(),
    this.mustChangePassword = false,
    this.designation,
  });

  final int id;
  final String name;
  final String? email;
  final String? phone;
  final String? username;
  final String role; // SUPER_ADMIN | OWNER | STAFF
  final int? businessId;
  final String? businessName;
  final String? planCode;
  final String? planName;
  final PlanFeatures features;
  final bool mustChangePassword;
  final String? designation;

  bool get isAdmin => role == 'SUPER_ADMIN';
  bool get isOwner => role == 'OWNER';
  bool get isTeam => role == 'STAFF';

  factory SessionUser.fromJson(Map<String, dynamic> json) {
    final plan = json['plan'] is Map
        ? Map<String, dynamic>.from(json['plan'] as Map)
        : null;
    int? businessId = (json['businessId'] as num?)?.toInt();
    String? businessName = json['businessName']?.toString();
    if (businessId == null && json['business'] is Map) {
      final business = Map<String, dynamic>.from(json['business'] as Map);
      businessId = (business['id'] as num?)?.toInt();
      businessName ??= business['name']?.toString();
    }
    if (businessId == null &&
        json['ownedBusinesses'] is List &&
        (json['ownedBusinesses'] as List).isNotEmpty) {
      final first = Map<String, dynamic>.from(
          (json['ownedBusinesses'] as List).first as Map);
      businessId = (first['id'] as num?)?.toInt();
      businessName ??= first['name']?.toString();
    }
    if (businessId == null && json['staffBusiness'] is Map) {
      final staff = Map<String, dynamic>.from(json['staffBusiness'] as Map);
      businessId = (staff['id'] as num?)?.toInt();
      businessName ??= staff['name']?.toString();
    }
    return SessionUser(
      id: (json['id'] as num?)?.toInt() ?? 0,
      name: json['name']?.toString() ?? '',
      email: json['email']?.toString(),
      phone: json['phone']?.toString(),
      username: json['username']?.toString(),
      role: json['role']?.toString() ?? 'OWNER',
      businessId: businessId,
      businessName: businessName,
      planCode: plan?['code']?.toString(),
      planName: plan?['name']?.toString(),
      features: PlanFeatures.fromJson(
        plan?['features'] is Map
            ? Map<String, dynamic>.from(plan!['features'] as Map)
            : null,
      ),
      mustChangePassword: json['mustChangePassword'] == true,
      designation: json['designation']?.toString(),
    );
  }
}

class Session {
  Session._();
  static SessionUser? user;

  static Future<SessionUser?> restore() async {
    try {
      await ApiClient.instance.init();
      if (!ApiClient.instance.hasToken) return null;
      final data = await ApiClient.instance.get(Endpoints.me);
      user = SessionUser.fromJson(Map<String, dynamic>.from(data as Map));
      return user;
    } catch (_) {
      return null;
    }
  }

  static Future<SessionUser> login(String identifier, String password) async {
    final data = await ApiClient.instance.post(Endpoints.login, {
      'identifier': identifier,
      'password': password,
    });
    return _finishAuth(data);
  }

  /// Google sign-in: backend verifies the idToken at /api/auth/google.
  static Future<SessionUser> loginWithGoogle(String idToken) async {
    final data = await ApiClient.instance
        .post(Endpoints.googleLogin, {'idToken': idToken});
    return _finishAuth(data);
  }

  static Future<SessionUser> _finishAuth(dynamic data) async {
    final map = Map<String, dynamic>.from(data as Map);
    await ApiClient.instance.saveTokens(
      map['accessToken'].toString(),
      map['refreshToken']?.toString(),
    );
    final userJson = Map<String, dynamic>.from(map['user'] as Map);
    if (map['plan'] != null && userJson['plan'] == null) {
      userJson['plan'] = map['plan'];
    }
    // Login payload may not carry business; refresh from /me for routing.
    try {
      final me = await ApiClient.instance.get(Endpoints.me);
      user = SessionUser.fromJson(Map<String, dynamic>.from(me as Map));
    } catch (_) {
      user = SessionUser.fromJson(userJson);
    }
    PushService.instance.registerAfterLogin();
    return user!;
  }

  static Future<void> refresh() async {
    final me = await ApiClient.instance.get(Endpoints.me);
    user = SessionUser.fromJson(Map<String, dynamic>.from(me as Map));
  }

  static Future<void> logout() async {
    await PushService.instance.unregister();
    try {
      await ApiClient.instance.post(Endpoints.logout);
    } catch (_) {}
    await ApiClient.instance.clearTokens();
    user = null;
  }
}
