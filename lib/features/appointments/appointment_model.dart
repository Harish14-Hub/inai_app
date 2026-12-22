import 'package:intl/intl.dart';

class Appointment {
  const Appointment({
    required this.id,
    required this.visitorName,
    this.visitorPhone,
    this.visitorEmail,
    this.purpose,
    this.notes,
    this.scheduledAt,
    required this.status,
    this.passCode,
    this.passStatus,
    this.businessName,
  });

  final int id;
  final String visitorName;
  final String? visitorPhone;
  final String? visitorEmail;
  final String? purpose;
  final String? notes;
  final DateTime? scheduledAt;
  final String status;
  final String? passCode;
  final String? passStatus;
  final String? businessName;

  bool get isUpcoming => status.toUpperCase() == 'UPCOMING';
  bool get isCheckedIn =>
      status.toUpperCase() == 'CHECKED_IN' ||
      status.toUpperCase() == 'COMPLETED';
  bool get isPast =>
      scheduledAt != null && scheduledAt!.isBefore(DateTime.now());

  String get dateLabel => scheduledAt == null
      ? ''
      : DateFormat('EEE, d MMM yyyy').format(scheduledAt!.toLocal());
  String get timeLabel => scheduledAt == null
      ? ''
      : DateFormat('h:mm a').format(scheduledAt!.toLocal());

  factory Appointment.fromJson(Map<String, dynamic> json) {
    final pass = json['pass'] is Map
        ? Map<String, dynamic>.from(json['pass'] as Map)
        : null;
    final business = json['business'] is Map
        ? Map<String, dynamic>.from(json['business'] as Map)
        : null;
    return Appointment(
      id: (json['id'] as num?)?.toInt() ?? 0,
      visitorName: json['visitorName']?.toString() ?? 'Visitor',
      visitorPhone: json['visitorPhone']?.toString(),
      visitorEmail: json['visitorEmail']?.toString(),
      purpose: json['purpose']?.toString(),
      notes: json['notes']?.toString(),
      scheduledAt: DateTime.tryParse(json['scheduledAt']?.toString() ?? ''),
      status: json['status']?.toString() ?? 'UPCOMING',
      passCode: pass?['passCode']?.toString() ?? json['passCode']?.toString(),
      passStatus: pass?['status']?.toString(),
      businessName: business?['name']?.toString(),
    );
  }

  static List<Appointment> listFrom(dynamic data) {
    dynamic items = data;
    if (data is Map) items = data['items'] ?? data['appointments'] ?? [];
    if (items is! List) return [];
    return items
        .whereType<Map>()
        .map((e) => Appointment.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

String normalizeIndianPhone(String value) {
  var digits = value.replaceAll(RegExp(r'\D'), '');
  if (digits.length == 12 && digits.startsWith('91')) {
    digits = digits.substring(2);
  } else if (digits.length == 11 && digits.startsWith('0')) {
    digits = digits.substring(1);
  }
  return digits;
}

bool isValidIndianPhone(String value) =>
    RegExp(r'^[6-9]\d{9}$').hasMatch(normalizeIndianPhone(value));
