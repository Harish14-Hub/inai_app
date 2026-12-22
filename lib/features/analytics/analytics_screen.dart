import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../billing/billing_screen.dart';
import '../../core/file_export.dart';

/// Owner Dashboard (analytics merged into one Dashboard — no separate
/// Overview/Analytics menu). Range 7/30/90d, activity chart, stats,
/// status split, top purposes, team check-ins, Export PDF.
/// Backend: GET /api/analytics/overview?range=, /api/analytics/dashboard.pdf
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  String _range = '30d';
  Map<String, dynamic>? _data;
  bool _loading = true;
  bool _locked = false;
  bool _exporting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
      _locked = false;
    });
    try {
      final data = await ApiClient.instance
          .get(Endpoints.analyticsOverview, query: {'range': _range});
      if (mounted && data is Map) {
        setState(() => _data = Map<String, dynamic>.from(data));
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _locked = e.statusCode == 403 || e.code == 'FEATURE_LOCKED';
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Something went wrong. Please try again.');
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _exportPdf() async {
    setState(() => _exporting = true);
    try {
      await downloadAndShare(
        Endpoints.dashboardPdf,
        query: <String, dynamic>{'range': _range},
        filename: 'inaai-dashboard-$_range.pdf',
        mimeType: 'application/pdf',
      );
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Could not download the PDF.');
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  int _num(String key) => (_data?[key] as num?)?.toInt() ?? 0;

  List<Map<String, dynamic>> _rows(String key) =>
      (_data?[key] as List? ?? const [])
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();

  String get _peakHour {
    final hour = (_data?['peakHour'] as num?)?.toInt();
    if (hour == null) return '—';
    return DateFormat('h a').format(DateTime(2026, 1, 1, hour));
  }

  String _dayLabel(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null ? '' : DateFormat('d MMM').format(date);
  }

  Widget _chart() {
    final perDay = _rows('perDay');
    if (perDay.isEmpty) return const SizedBox.shrink();
    final maxCount = perDay.fold<int>(
        1, (m, d) => math.max(m, (d['count'] as num?)?.toInt() ?? 0));
    return PremiumCard(
      black: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'APPOINTMENTS PER DAY',
            style: TextStyle(
              color: Colors.white54,
              fontSize: 11,
              letterSpacing: 1.2,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 150,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final day in perDay)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 650),
                        curve: Curves.easeOutCubic,
                        height: 12 +
                            118 *
                                (((day['count'] as num?)?.toDouble() ?? 0) /
                                    maxCount),
                        decoration: BoxDecoration(
                          color: ((day['count'] as num?)?.toInt() ?? 0) ==
                                  maxCount
                              ? AppColors.yellow
                              : Colors.white24,
                          borderRadius: BorderRadius.circular(6),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(_dayLabel(perDay.first['date']),
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
              Text(_dayLabel(perDay.last['date']),
                  style: const TextStyle(color: Colors.white54, fontSize: 11)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _barRows({
    required String title,
    required List<(String, int)> rows,
    required String emptyText,
  }) {
    final maxValue =
        rows.fold<int>(1, (m, r) => math.max(m, r.$2));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(title: title),
        const SizedBox(height: 14),
        if (rows.isEmpty)
          Text(emptyText, style: const TextStyle(color: AppColors.grey))
        else
          PremiumCard(
            child: Column(
              children: [
                for (var i = 0; i < rows.length; i++) ...[
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          rows[i].$1,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Text('${rows[i].$2}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 7),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      value: rows[i].$2 / maxValue,
                      minHeight: 8,
                      backgroundColor: AppColors.surface,
                      color: AppColors.yellow,
                    ),
                  ),
                  if (i != rows.length - 1) const SizedBox(height: 16),
                ],
              ],
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final purposes = _rows('topPurposes');
    final byStatus = _rows('byStatus');
    final team = _rows('teamCheckIns');
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('Dashboard',
            style: TextStyle(fontWeight: FontWeight.w800)),
        actions: [
          if (!_locked)
            TextButton.icon(
              onPressed: _exporting || _loading ? null : _exportPdf,
              icon: _exporting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2.2, color: AppColors.black),
                    )
                  : const Icon(Icons.picture_as_pdf_outlined,
                      color: AppColors.black),
              label: const Text(
                'Export PDF',
                style: TextStyle(
                    color: AppColors.black, fontWeight: FontWeight.w800),
              ),
            ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.black,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              Row(
                children: [
                  for (final (value, label) in const <(String, String)>[
                    ('7d', '7 days'),
                    ('30d', '30 days'),
                    ('90d', '90 days'),
                  ])
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(label),
                        selected: _range == value,
                        showCheckmark: false,
                        selectedColor: AppColors.yellow,
                        backgroundColor: AppColors.surface,
                        side: const BorderSide(color: AppColors.line),
                        labelStyle: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: _range == value
                              ? AppColors.black
                              : AppColors.grey,
                        ),
                        onSelected: (_) {
                          setState(() => _range = value);
                          _load();
                        },
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 20),
              if (_loading)
                const Column(children: [
                  ShimmerBox(height: 170),
                  SizedBox(height: 12),
                  ShimmerBox(height: 118),
                ])
              else if (_locked)
                EmptyState(
                  icon: Icons.lock_rounded,
                  title: 'Dashboard is locked',
                  message:
                      'Analytics is not included in your current plan. Upgrade to unlock it.',
                  actionLabel: 'View plans',
                  onAction: () => Navigator.push(
                    context,
                    PremiumPageRoute(builder: (_) => const BillingScreen()),
                  ),
                )
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: "Can't load dashboard",
                  message: _error!,
                  actionLabel: 'Retry',
                  onAction: _load,
                )
              else ...[
                _chart(),
                const SizedBox(height: 14),
                Row(children: [
                  Expanded(
                    child: StatCard(
                        label: 'Appointments', value: '${_num('total')}'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                      label: 'Checked in',
                      value: '${_num('checkedIn')}',
                      caption: '${_num('checkInRate')}% check-in rate',
                    ),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'No show',
                      value: '${_num('noShow')}',
                      caption: '${_num('noShowRate')}% no-show rate',
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(
                        label: 'Upcoming', value: '${_num('upcoming')}'),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: StatCard(
                        label: 'Cancelled', value: '${_num('cancelled')}'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: StatCard(label: 'Peak hour', value: _peakHour),
                  ),
                ]),
                const SizedBox(height: 12),
                Row(children: [
                  Expanded(
                    child: StatCard(
                      label: 'Repeat visitors',
                      value: '${_num('repeatVisitors')}',
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(child: SizedBox.shrink()),
                ]),
                const SizedBox(height: 26),
                _barRows(
                  title: 'By status',
                  rows: [
                    for (final row in byStatus)
                      (
                        row['label']?.toString() ??
                            row['status']?.toString() ??
                            'Status',
                        (row['count'] as num?)?.toInt() ?? 0,
                      ),
                  ],
                  emptyText: 'No appointments in this period.',
                ),
                const SizedBox(height: 26),
                _barRows(
                  title: 'Top purposes',
                  rows: [
                    for (final row in purposes)
                      (
                        row['purpose']?.toString() ?? 'Visit',
                        (row['count'] as num?)?.toInt() ?? 0,
                      ),
                  ],
                  emptyText: 'No purposes recorded in this period.',
                ),
                const SizedBox(height: 26),
                _barRows(
                  title: 'Team check-ins',
                  rows: [
                    for (final row in team)
                      (
                        row['name']?.toString() ?? 'Team member',
                        (row['count'] as num?)?.toInt() ?? 0,
                      ),
                  ],
                  emptyText: 'No QR check-ins by team in this period.',
                ),
              ],
            ].staggered(),
          ),
        ),
      ),
    );
  }
}
