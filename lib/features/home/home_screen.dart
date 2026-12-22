import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/file_export.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import '../appointments/appointment_detail.dart';
import '../appointments/appointment_model.dart';
import '../appointments/appointments_screen.dart';
import '../appointments/create_appointment.dart';
import '../billing/billing_screen.dart';
import '../todos/todos_screen.dart';
import '../verify/verify_screen.dart';

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
int _int(dynamic v) => (v as num?)?.toInt() ?? 0;

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  String _range = '7d';
  Map<String, dynamic> _overview = {};
  List<Appointment> _recent = [];
  int _page = 1;
  int _totalPages = 1;
  int _todoTotal = 0;
  int _todoDone = 0;
  bool _loading = true;
  bool _exporting = false;
  String? _error;

  bool get _hasAnalytics => Session.user?.features.analytics == true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Future.wait([_loadOverview(), _loadRecent(), _loadTodos()]);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadOverview() async {
    if (_hasAnalytics) {
      try {
        final data = await ApiClient.instance
            .get(Endpoints.dashboard, query: {'range': _range});
        _overview = _map(data);
        return;
      } on ApiException {
        // Fall through to local computation.
      }
    }
    // Staff / no-analytics fallback: compute from appointments.
    final data = await ApiClient.instance
        .get(Endpoints.appointments, query: {'limit': 100});
    final items = Appointment.listFrom(data);
    final days = _range == '7d' ? 7 : (_range == '30d' ? 30 : 90);
    final today = DateTime.now();
    final perDay = <Map<String, dynamic>>[];
    for (var i = days - 1; i >= 0; i--) {
      final day = DateTime(today.year, today.month, today.day - i);
      final count = items.where((a) {
        final d = a.scheduledAt?.toLocal();
        return d != null &&
            d.year == day.year &&
            d.month == day.month &&
            d.day == day.day;
      }).length;
      perDay.add({
        'date': DateFormat('yyyy-MM-dd').format(day),
        'count': count,
      });
    }
    _overview = {
      'total': items.length,
      'checkedIn': items.where((a) => a.isCheckedIn).length,
      'upcoming': items.where((a) => a.isUpcoming).length,
      'noShow':
          items.where((a) => a.status.toUpperCase() == 'NO_SHOW').length,
      'perDay': perDay,
    };
  }

  Future<void> _loadRecent() async {
    final data = await ApiClient.instance.get(
      Endpoints.appointments,
      query: {'limit': 5, 'page': _page},
    );
    _recent = Appointment.listFrom(data);
    final pagination = _map(_map(data)['pagination']);
    _totalPages = math.max(1, _int(pagination['totalPages']));
  }

  Future<void> _loadTodos() async {
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final data =
          await ApiClient.instance.get(Endpoints.todos, query: {'date': today});
      final map = _map(data);
      _todoTotal = _int(map['total']);
      _todoDone = _int(map['done']);
    } catch (_) {
      _todoTotal = 0;
      _todoDone = 0;
    }
  }

  Future<void> _changePage(int delta) async {
    final next = (_page + delta).clamp(1, _totalPages).toInt();
    if (next == _page) return;
    setState(() => _page = next);
    try {
      await _loadRecent();
      if (mounted) setState(() {});
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    }
  }

  Future<void> _exportPdf() async {
    if (!_hasAnalytics) {
      showSnack(context, 'Dashboard PDF needs the analytics plan feature.');
      return;
    }
    setState(() => _exporting = true);
    try {
      await downloadAndShare(
        Endpoints.dashboardPdf,
        query: {'range': _range},
        filename: 'inaai-dashboard-$_range.pdf',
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

  Future<void> _scanSheet() async {
    final verified = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const _ScanSheet(),
    );
    if (verified == true) _load();
  }

  void _push(Widget screen) =>
      Navigator.push(context, PremiumPageRoute(builder: (_) => screen));

  String get _greeting {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  Widget _activityBars() {
    final perDay = (_overview['perDay'] as List? ?? const [])
        .whereType<Map>()
        .map(_map)
        .toList();
    if (perDay.isEmpty) return const SizedBox.shrink();
    final maxCount =
        perDay.map((d) => _int(d['count'])).fold(0, math.max);
    // Thin out labels so 30/90-day bars stay readable.
    final step = perDay.length <= 7 ? 1 : (perDay.length <= 30 ? 5 : 15);
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Activity',
                    style:
                        TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
              ),
              for (final range in ['7d', '30d', '90d'])
                Padding(
                  padding: const EdgeInsets.only(left: 6),
                  child: ChoiceChip(
                    label: Text(range.replaceAll('d', ' days')),
                    selected: _range == range,
                    showCheckmark: false,
                    selectedColor: AppColors.yellow,
                    backgroundColor: AppColors.surface,
                    side: const BorderSide(color: AppColors.line),
                    labelStyle: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                      color:
                          _range == range ? AppColors.black : AppColors.grey,
                    ),
                    onSelected: (_) {
                      setState(() => _range = range);
                      _load();
                    },
                  ),
                ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            height: 110,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (var i = 0; i < perDay.length; i++)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 1.5),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 500),
                            curve: Curves.easeOutCubic,
                            height: maxCount == 0
                                ? 4
                                : 8 +
                                    78 *
                                        (_int(perDay[i]['count']) /
                                            maxCount),
                            decoration: BoxDecoration(
                              color: i == perDay.length - 1
                                  ? AppColors.yellow
                                  : AppColors.black,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            i % step == 0
                                ? (perDay[i]['date']?.toString() ?? '')
                                    .substring(8)
                                : '',
                            style: const TextStyle(
                                fontSize: 9, color: AppColors.grey),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final user = Session.user;
    final children = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const InaaiLogo(size: 24),
                const SizedBox(height: 14),
                Text(_greeting,
                    style: const TextStyle(
                        color: AppColors.grey, fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(user?.businessName ?? user?.name ?? 'inaai',
                    style: Theme.of(context).textTheme.headlineMedium),
              ],
            ),
          ),
          if (user?.planName != null)
            GestureDetector(
              onTap: () => _push(const BillingScreen()),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 13, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.yellow,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text('${user!.planName} plan',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 12)),
              ),
            ),
        ],
      ),
      const SizedBox(height: 20),
      Row(
        children: [
          Expanded(
            child: SizedBox(
              height: 54,
              child: ElevatedButton.icon(
                onPressed: _scanSheet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.yellow,
                  foregroundColor: AppColors.black,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28)),
                ),
                icon: const Icon(Icons.qr_code_scanner_rounded),
                label: const Text('Scan QR',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: SizedBox(
              height: 54,
              child: OutlinedButton.icon(
                onPressed: _exporting ? null : _exportPdf,
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.black,
                  side: const BorderSide(color: AppColors.line),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(28)),
                ),
                icon: _exporting
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2.2))
                    : const Icon(Icons.picture_as_pdf_rounded),
                label: const Text('Export PDF',
                    style: TextStyle(fontWeight: FontWeight.w800)),
              ),
            ),
          ),
        ],
      ),
      const SizedBox(height: 18),
      if (_loading)
        const Column(
          children: [
            Row(children: [
              Expanded(child: ShimmerBox(height: 118)),
              SizedBox(width: 12),
              Expanded(child: ShimmerBox(height: 118)),
            ]),
            SizedBox(height: 12),
            ShimmerBox(height: 180),
          ],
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
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Total',
                value: '${_int(_overview['total'])}',
                caption: 'appointments',
                black: true,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'Checked in',
                value: '${_int(_overview['checkedIn'])}',
                caption: 'visitors arrived',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: StatCard(
                label: 'Upcoming',
                value: '${_int(_overview['upcoming'])}',
                caption: 'passes waiting',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                label: 'No show',
                value: '${_int(_overview['noShow'])}',
                caption: 'missed visits',
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _activityBars(),
        const SizedBox(height: 16),
        PremiumCard(
          onTap: () => _push(const TodosScreen()),
          child: Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: const BoxDecoration(
                    color: AppColors.yellow, shape: BoxShape.circle),
                child: const Icon(Icons.checklist_rounded,
                    color: AppColors.black),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Today's To-Do",
                        style: TextStyle(
                            fontWeight: FontWeight.w800, fontSize: 16)),
                    const SizedBox(height: 3),
                    Text(
                      _todoTotal == 0
                          ? 'No tasks today. Tap to add.'
                          : '$_todoDone of $_todoTotal done',
                      style: const TextStyle(color: AppColors.grey),
                    ),
                    if (_todoTotal > 0) ...[
                      const SizedBox(height: 8),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: _todoDone / _todoTotal,
                          minHeight: 7,
                          backgroundColor: AppColors.surface,
                          color: AppColors.black,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const Icon(Icons.arrow_forward_rounded),
            ],
          ),
        ),
        const SizedBox(height: 22),
        SectionHeader(
          title: 'Recent visitors',
          actionLabel: 'New',
          onAction: () async {
            final created = await Navigator.push<bool>(
              context,
              PremiumPageRoute(
                  builder: (_) => const CreateAppointmentScreen()),
            );
            if (created == true) _load();
          },
        ),
        const SizedBox(height: 12),
        if (_recent.isEmpty)
          const EmptyState(
            icon: Icons.people_rounded,
            title: 'No visitors yet',
            message: 'Create an appointment to generate a pass.',
          )
        else ...[
          for (final appt in _recent) ...[
            AppointmentCard(
              appointment: appt,
              onTap: () async {
                final changed = await Navigator.push<bool>(
                  context,
                  PremiumPageRoute(
                      builder: (_) =>
                          AppointmentDetailScreen(appointment: appt)),
                );
                if (changed == true) _load();
              },
            ),
            const SizedBox(height: 10),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              IconButton(
                onPressed: _page > 1 ? () => _changePage(-1) : null,
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              Text('$_page / $_totalPages',
                  style: const TextStyle(fontWeight: FontWeight.w800)),
              IconButton(
                onPressed:
                    _page < _totalPages ? () => _changePage(1) : null,
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Center(
          child: TextButton(
            onPressed: () => _push(const VerifyScreen()),
            child: const Text('Open verify',
                style: TextStyle(
                    color: AppColors.black, fontWeight: FontWeight.w700)),
          ),
        ),
      ],
    ];

    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.black,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 110),
            children: children.staggered(),
          ),
        ),
      ),
    );
  }
}

/// Scan QR bottom sheet: camera + manual code, verifies in place.
class _ScanSheet extends StatefulWidget {
  const _ScanSheet();

  @override
  State<_ScanSheet> createState() => _ScanSheetState();
}

class _ScanSheetState extends State<_ScanSheet> {
  final _code = TextEditingController();
  MobileScannerController? _scanner;
  bool _busy = false;
  String? _result;
  bool _ok = false;

  @override
  void dispose() {
    _code.dispose();
    _scanner?.dispose();
    super.dispose();
  }

  Future<void> _verify(String raw, {required bool manual}) async {
    if (_busy || raw.trim().isEmpty) return;
    setState(() {
      _busy = true;
      _result = null;
    });
    try {
      final data = await ApiClient.instance.post(Endpoints.verifyScan, {
        'code': raw.trim(),
        'method': manual ? 'MANUAL_ID' : 'QR_SCAN',
      });
      final map = _map(data);
      final visitor = _map(map['visitor']);
      if (!mounted) return;
      setState(() {
        _ok = true;
        _result =
            'Checked in: ${visitor['name'] ?? 'Visitor'}${visitor['purpose'] != null ? ' · ${visitor['purpose']}' : ''}';
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _ok = false;
          _result = e.message;
        });
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    _scanner ??= MobileScannerController(
      detectionSpeed: DetectionSpeed.noDuplicates,
    );
    return Container(
      margin: const EdgeInsets.all(14),
      padding: EdgeInsets.fromLTRB(
          22, 22, 22, 22 + MediaQuery.of(context).viewInsets.bottom),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(32),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Scan QR',
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 240,
              width: double.infinity,
              child: MobileScanner(
                controller: _scanner,
                onDetect: (capture) {
                  for (final barcode in capture.barcodes) {
                    final value = barcode.rawValue;
                    if (value != null && value.isNotEmpty) {
                      _verify(value, manual: false);
                      break;
                    }
                  }
                },
              ),
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _code,
                  decoration:
                      const InputDecoration(labelText: 'Or enter pass code'),
                  onSubmitted: (v) => _verify(v, manual: true),
                ),
              ),
              const SizedBox(width: 10),
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed:
                      _busy ? null : () => _verify(_code.text, manual: true),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.black,
                    foregroundColor: AppColors.yellow,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  child: const Text('Verify',
                      style: TextStyle(fontWeight: FontWeight.w800)),
                ),
              ),
            ],
          ),
          if (_busy) ...[
            const SizedBox(height: 14),
            const LinearProgressIndicator(color: AppColors.black),
          ],
          if (_result != null) ...[
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: _ok ? AppColors.green : AppColors.red, width: 1.6),
              ),
              child: Text(_result!,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ],
          const SizedBox(height: 12),
          PremiumButton(
            label: 'Done',
            yellow: true,
            onPressed: () => Navigator.pop(context, _ok),
          ),
        ],
      ),
    );
  }
}
