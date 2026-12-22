import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:intl/intl.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

class VerifyScreen extends StatefulWidget {
  const VerifyScreen({super.key});

  @override
  State<VerifyScreen> createState() => _VerifyScreenState();
}

class _VerifyScreenState extends State<VerifyScreen> {
  final _code = TextEditingController();
  MobileScannerController? _scanner;
  bool _cameraOn = false;
  bool _busy = false;
  bool _loadingLogs = true;
  Map<String, dynamic>? _result;
  String? _error;
  List<Map<String, dynamic>> _logs = const [];

  @override
  void initState() {
    super.initState();
    _loadLogs();
  }

  @override
  void dispose() {
    _code.dispose();
    _scanner?.dispose();
    super.dispose();
  }

  Future<void> _loadLogs() async {
    try {
      final data = await ApiClient.instance.get(Endpoints.verifyLogs, query: {'limit': 20});
      final items = _map(data)['items'];
      if (!mounted) return;
      setState(() {
        _logs = items is List
            ? items.map(_map).toList()
            : const [];
        _loadingLogs = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingLogs = false);
    }
  }

  Future<void> _verify(String rawCode, {required bool manual}) async {
    final code = rawCode.trim();
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
      _result = null;
    });
    try {
      final data = await ApiClient.instance.post(Endpoints.verifyScan, {
        'code': code,
        'method': manual ? 'MANUAL_ID' : 'QR_SCAN',
      });
      if (!mounted) return;
      setState(() => _result = _map(data));
      _code.clear();
      _loadLogs();
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
      _loadLogs();
    } catch (_) {
      if (mounted) setState(() => _error = 'Verification failed. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _toggleCamera() {
    if (_cameraOn) {
      _scanner?.stop();
      setState(() => _cameraOn = false);
    } else {
      _scanner ??= MobileScannerController(
        detectionSpeed: DetectionSpeed.noDuplicates,
        facing: CameraFacing.back,
      );
      setState(() {
        _cameraOn = true;
        _error = null;
      });
    }
  }

  void _onDetect(BarcodeCapture capture) {
    final value = capture.barcodes.isEmpty
        ? null
        : capture.barcodes.first.rawValue;
    if (value == null || value.isEmpty || _busy) return;
    _scanner?.stop();
    setState(() => _cameraOn = false);
    _verify(value, manual: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: RefreshIndicator(
          color: AppColors.black,
          onRefresh: _loadLogs,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 28, 24, 110),
            children: [
              const Text(
                'RECEPTION',
                style: TextStyle(
                  letterSpacing: 2,
                  fontWeight: FontWeight.w700,
                  color: AppColors.grey,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Text('Verify pass',
                      style: Theme.of(context).textTheme.displayLarge)
                  .animate()
                  .fadeIn(duration: 500.ms)
                  .slideY(begin: 0.1, end: 0),
              const SizedBox(height: 24),
              PremiumCard(
                black: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: const BoxDecoration(
                            color: AppColors.yellow,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(Icons.qr_code_scanner_rounded,
                              color: AppColors.black, size: 26),
                        ),
                        const SizedBox(width: 16),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Ready to verify',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              SizedBox(height: 3),
                              Text(
                                'Scan the visitor QR or enter the pass code.',
                                style: TextStyle(color: Colors.white60),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_cameraOn) ...[
                      const SizedBox(height: 20),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: SizedBox(
                          height: 300,
                          child: MobileScanner(
                            controller: _scanner,
                            onDetect: _onDetect,
                            errorBuilder: (context, error, child) {
                              return Container(
                                color: Colors.white10,
                                alignment: Alignment.center,
                                padding: const EdgeInsets.all(24),
                                child: const Text(
                                  'Camera could not open. Allow camera permission in Settings, or enter the pass code below.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(color: Colors.white70),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 20),
                    PremiumButton(
                      label: _cameraOn ? 'Stop camera' : 'Start camera',
                      yellow: true,
                      onPressed: _busy ? null : _toggleCamera,
                    ),
                  ],
                ),
              ).animate().fadeIn(duration: 500.ms, delay: 80.ms).slideY(
                  begin: 0.06, end: 0, duration: 500.ms, delay: 80.ms),
              const SizedBox(height: 18),
              PremiumCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Pass code',
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _code,
                      textCapitalization: TextCapitalization.characters,
                      autocorrect: false,
                      onSubmitted: (v) => _verify(v, manual: true),
                      decoration: const InputDecoration(
                        labelText: 'Pass code',
                        prefixIcon: Icon(Icons.confirmation_number_outlined),
                      ),
                    ),
                    const SizedBox(height: 14),
                    PremiumButton(
                      label: 'Verify now',
                      loading: _busy,
                      onPressed: () => _verify(_code.text, manual: true),
                    ),
                  ],
                ),
              ),
              if (_result != null) ...[
                const SizedBox(height: 18),
                _ResultCard(result: _result!),
              ],
              if (_error != null) ...[
                const SizedBox(height: 18),
                PremiumCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        margin: const EdgeInsets.only(top: 5),
                        decoration: const BoxDecoration(
                          color: AppColors.red,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _error!,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.w700),
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(duration: 350.ms).shakeX(amount: 3),
              ],
              const SizedBox(height: 28),
              const SectionHeader(title: 'Scan history'),
              const SizedBox(height: 12),
              if (_loadingLogs)
                const ShimmerBox(height: 120)
              else if (_logs.isEmpty)
                const EmptyState(
                  icon: Icons.history_rounded,
                  title: 'No scans yet',
                  message: 'Verified visitors will appear here.',
                )
              else
                ...[
                  for (final log in _logs)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _LogCard(log: log),
                    ),
                ].staggered(),
            ],
          ),
        ),
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});
  final Map<String, dynamic> result;

  @override
  Widget build(BuildContext context) {
    final visitor = _map(result['visitor']);
    final pass = _map(result['pass']);
    final business = _map(result['business']);
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppColors.black,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.green, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 54,
                height: 54,
                decoration: const BoxDecoration(
                  color: AppColors.yellow,
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_rounded,
                    color: AppColors.black, size: 30),
              ).animate().scale(
                  duration: 500.ms, curve: Curves.easeOutBack),
              const SizedBox(width: 16),
              Expanded(
                child: Text(
                  result['message']?.toString() ?? 'Check-in successful',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          _row('Visitor', visitor['name']),
          _row('Purpose', visitor['purpose']),
          _row('Business', business['name']),
          _row('Pass code', pass['passCode']),
        ],
      ),
    ).animate().fadeIn(duration: 450.ms).slideY(begin: 0.08, end: 0);
  }

  Widget _row(String label, dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 96,
            child: Text(label,
                style: const TextStyle(color: Colors.white54, fontSize: 13)),
          ),
          Expanded(
            child: Text(
              value.toString(),
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _LogCard extends StatelessWidget {
  const _LogCard({required this.log});
  final Map<String, dynamic> log;

  @override
  Widget build(BuildContext context) {
    final result = log['result']?.toString() ?? '';
    final when = DateTime.tryParse(log['scannedAt']?.toString() ?? '');
    return PremiumCard(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  log['visitorName']?.toString() ?? 'Visitor',
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 3),
                Text(
                  [
                    if (log['purpose'] != null) log['purpose'].toString(),
                    if (log['passCode'] != null) log['passCode'].toString(),
                    if (when != null)
                      DateFormat('d MMM, h:mm a').format(when.toLocal()),
                  ].join(' · '),
                  style: const TextStyle(color: AppColors.grey, fontSize: 13),
                ),
                if (log['scannedByName'] != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    'Scanned by ${log['scannedByName']}',
                    style:
                        const TextStyle(color: AppColors.grey, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
          StatusDotBadge(status: result == 'VALID' ? 'CHECKED_IN' : 'CANCELLED'),
        ],
      ),
    );
  }
}
