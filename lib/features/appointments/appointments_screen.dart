import 'dart:async';

import 'package:intl/intl.dart';

import 'package:flutter/material.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/file_export.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../billing/billing_screen.dart';
import 'appointment_detail.dart';
import 'appointment_model.dart';
import 'create_appointment.dart';

class AppointmentCard extends StatelessWidget {
  const AppointmentCard({super.key, required this.appointment, this.onTap});
  final Appointment appointment;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final initials = appointment.visitorName.trim().isEmpty
        ? 'V'
        : appointment.visitorName.trim()[0].toUpperCase();
    return PremiumCard(
      onTap: onTap,
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            width: 50,
            height: 50,
            decoration: const BoxDecoration(
                color: AppColors.black, shape: BoxShape.circle),
            alignment: Alignment.center,
            child: Text(initials,
                style: const TextStyle(
                    color: AppColors.yellow,
                    fontWeight: FontWeight.w800,
                    fontSize: 18)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(appointment.visitorName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 16)),
                const SizedBox(height: 3),
                Text(
                  [
                    if (appointment.purpose != null &&
                        appointment.purpose!.isNotEmpty)
                      appointment.purpose!,
                    if (appointment.dateLabel.isNotEmpty)
                      '${appointment.dateLabel} · ${appointment.timeLabel}',
                  ].join('  ·  '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: AppColors.grey, fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusDotBadge(status: appointment.status),
        ],
      ),
    );
  }
}


class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  int _tab = 0; // 0 appointments, 1 visitors
  String _status = 'ALL';
  String _dateFilter = 'ALL';
  String _search = '';
  int _page = 1;
  int _totalPages = 1;
  Timer? _debounce;
  List<Appointment> _items = [];
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  static const _statusOptions = <(String, String)>[
    ('ALL', 'All status'),
    ('UPCOMING', 'Upcoming'),
    ('CHECKED_IN', 'Checked in'),
    ('NO_SHOW', 'No show'),
    ('CANCELLED', 'Cancelled'),
  ];

  static const _dateOptions = <(String, String)>[
    ('ALL', 'All dates'),
    ('TODAY', 'Today'),
    ('WEEK', 'This week'),
    ('MONTH', 'This month'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  (String?, String?) get _dateRange {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    switch (_dateFilter) {
      case 'TODAY':
        return (
          today.toUtc().toIso8601String(),
          today.add(const Duration(days: 1)).toUtc().toIso8601String()
        );
      case 'WEEK':
        final monday = today.subtract(Duration(days: today.weekday - 1));
        return (
          monday.toUtc().toIso8601String(),
          monday.add(const Duration(days: 7)).toUtc().toIso8601String()
        );
      case 'MONTH':
        return (
          DateTime(now.year, now.month).toUtc().toIso8601String(),
          DateTime(now.year, now.month + 1).toUtc().toIso8601String()
        );
      default:
        return (null, null);
    }
  }

  Map<String, dynamic> _query({bool export = false}) {
    final (from, to) = _dateRange;
    return {
      'limit': export ? 100 : 20,
      'page': export ? 1 : _page,
      if (_status != 'ALL') 'status': _status,
      if (_search.isNotEmpty) 'search': _search,
      if (from != null) 'from': from,
      if (to != null) 'to': to,
      if (export) 'export': 'true',
    };
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await ApiClient.instance
          .get(Endpoints.appointments, query: _query());
      if (!mounted) return;
      final pagination =
          data is Map && data['pagination'] is Map
              ? Map<String, dynamic>.from(data['pagination'] as Map)
              : <String, dynamic>{};
      setState(() {
        _items = Appointment.listFrom(data);
        _totalPages =
            ((pagination['totalPages'] as num?)?.toInt() ?? 1).clamp(1, 9999).toInt();
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _resetAndLoad() {
    _page = 1;
    _load();
  }

  Future<void> _openDetail(Appointment appt) async {
    final changed = await Navigator.push<bool>(
      context,
      PremiumPageRoute(
          builder: (_) => AppointmentDetailScreen(appointment: appt)),
    );
    if (changed == true) _load();
  }

  Future<void> _create() async {
    final created = await Navigator.push<bool>(
      context,
      PremiumPageRoute(builder: (_) => const CreateAppointmentScreen()),
    );
    if (created == true) _load();
  }

  Future<void> _exportCsv() async {
    setState(() => _exporting = true);
    try {
      // Backend gates export=true (owner + exportCsv plan feature).
      final data = await ApiClient.instance
          .get(Endpoints.visitorsExportCsv, query: _query(export: true));
      final items = Appointment.listFrom(data);
      final lines = <String>[
        'Visitor,Phone,Email,Purpose,Date,Time,Status,Pass code',
        for (final a in items)
          [
            a.visitorName,
            a.visitorPhone,
            a.visitorEmail,
            a.purpose,
            a.dateLabel,
            a.timeLabel,
            StatusDotBadge.labelFor(a.status),
            a.passCode,
          ].map(csvCell).join(','),
      ];
      await shareTextFile(
        lines.join('\n'),
        filename:
            'inaai-visitors-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.csv',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Export failed. Try again.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      final (from, to) = _dateRange;
      await downloadAndShare(
        Endpoints.visitorsExportPdf,
        query: {
          'scope': switch (_status) {
            'CHECKED_IN' => 'checked',
            'CANCELLED' => 'cancelled',
            'UPCOMING' => 'upcoming',
            'NO_SHOW' => 'noshow',
            _ => 'all',
          },
          if (_search.isNotEmpty) 'search': _search,
          if (from != null) 'from': from,
          if (to != null) 'to': to,
        },
        filename:
            'inaai-visitors-${DateFormat('yyyy-MM-dd').format(DateTime.now())}.pdf',
        mimeType: 'application/pdf',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Export failed. Try again.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Widget _lockedVisitors() {
    return EmptyState(
      icon: Icons.lock_rounded,
      title: 'Visitor history is locked',
      message: 'Upgrade your plan to see every visitor record here.',
      actionLabel: 'View plans',
      onAction: () => Navigator.push(
        context,
        PremiumPageRoute(builder: (_) => const BillingScreen()),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final features = Session.user?.features ?? const PlanFeatures();
    final visitorsLocked = _tab == 1 && !features.visitorHistory;

    return Scaffold(
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        backgroundColor: AppColors.yellow,
        foregroundColor: AppColors.black,
        icon: const Icon(Icons.add_rounded),
        label: const Text('New appointment',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.black,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Appointments',
                        style: Theme.of(context).textTheme.headlineMedium),
                  ),
                  if (_tab == 1 && !visitorsLocked) ...[
                    OutlinedButton(
                      onPressed: _exporting ? null : _exportCsv,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.black,
                        side: const BorderSide(color: AppColors.line),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      child: const Text('CSV',
                          style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      onPressed: _exporting ? null : _exportPdf,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.yellow,
                        foregroundColor: AppColors.black,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(24)),
                      ),
                      child: _exporting
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2))
                          : const Text('PDF',
                              style: TextStyle(fontWeight: FontWeight.w800)),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 16),
              InaaiTabs(
                labels: const ['Appointments', 'Visitors'],
                index: _tab,
                onChanged: (i) {
                  setState(() => _tab = i);
                  _resetAndLoad();
                },
              ),
              const SizedBox(height: 14),
              TextField(
                onChanged: (value) {
                  _debounce?.cancel();
                  _debounce = Timer(const Duration(milliseconds: 350), () {
                    _search = value.trim();
                    _resetAndLoad();
                  });
                },
                decoration: const InputDecoration(
                  labelText: 'Search visitor, purpose or pass code',
                  prefixIcon: Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: InaaiDropdown<String>(
                      label: 'Status',
                      value: _status,
                      options: _statusOptions,
                      onChanged: (v) {
                        setState(() => _status = v);
                        _resetAndLoad();
                      },
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InaaiDropdown<String>(
                      label: 'Date',
                      value: _dateFilter,
                      options: _dateOptions,
                      onChanged: (v) {
                        setState(() => _dateFilter = v);
                        _resetAndLoad();
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              if (visitorsLocked)
                _lockedVisitors()
              else if (_loading)
                Column(
                  children: [
                    for (var i = 0; i < 4; i++) ...[
                      const ShimmerBox(height: 84),
                      const SizedBox(height: 12),
                    ],
                  ],
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: "Can't load appointments",
                  message: _error!,
                  actionLabel: 'Retry',
                  onAction: _load,
                )
              else if (_items.isEmpty)
                EmptyState(
                  icon: Icons.calendar_month_rounded,
                  title: _tab == 1 ? 'No visitors yet' : 'No appointments',
                  message: 'Create an appointment to generate a visitor pass.',
                  actionLabel: 'New appointment',
                  onAction: _create,
                )
              else
                Column(
                  children: [
                    for (final appt in _items) ...[
                      AppointmentCard(
                        appointment: appt,
                        onTap: () => _openDetail(appt),
                      ),
                      const SizedBox(height: 12),
                    ],
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          onPressed: _page > 1
                              ? () {
                                  setState(() => _page--);
                                  _load();
                                }
                              : null,
                          icon: const Icon(Icons.chevron_left_rounded),
                        ),
                        Text('$_page / $_totalPages',
                            style:
                                const TextStyle(fontWeight: FontWeight.w800)),
                        IconButton(
                          onPressed: _page < _totalPages
                              ? () {
                                  setState(() => _page++);
                                  _load();
                                }
                              : null,
                          icon: const Icon(Icons.chevron_right_rounded),
                        ),
                      ],
                    ),
                  ].staggered(),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
