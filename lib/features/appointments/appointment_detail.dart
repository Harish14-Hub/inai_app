import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/file_export.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import 'appointment_model.dart';

class AppointmentDetailScreen extends StatefulWidget {
  const AppointmentDetailScreen({super.key, required this.appointment});
  final Appointment appointment;

  @override
  State<AppointmentDetailScreen> createState() =>
      _AppointmentDetailScreenState();
}

class _AppointmentDetailScreenState extends State<AppointmentDetailScreen> {
  late Appointment _appt;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _appt = widget.appointment;
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final data =
          await ApiClient.instance.get(Endpoints.appointment(_appt.id));
      if (data is Map && mounted) {
        setState(() => _appt =
            Appointment.fromJson(Map<String, dynamic>.from(data)));
      }
    } catch (_) {}
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } catch (_) {
      if (mounted) showSnack(context, 'Something went wrong. Try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<Map<String, dynamic>> _send(List<String> channels) async {
    final data = await ApiClient.instance.post(
      Endpoints.passSend(_appt.id),
      {'channels': channels},
    );
    return data is Map ? Map<String, dynamic>.from(data) : {};
  }

  Map<String, dynamic>? _resultFor(Map<String, dynamic> data, String channel) {
    final results = data['results'];
    if (results is List) {
      for (final r in results.whereType<Map>()) {
        if (r['channel'] == channel) return Map<String, dynamic>.from(r);
      }
    }
    return null;
  }

  Future<void> _whatsapp() => _run(() async {
        final data = await _send(['whatsapp']);
        final result = _resultFor(data, 'whatsapp');
        final url = result?['whatsappUrl']?.toString();
        if (url != null && url.isNotEmpty) {
          await launchUrl(Uri.parse(url),
              mode: LaunchMode.externalApplication);
        } else if (mounted) {
          showSnack(context,
              result?['reason']?.toString() ?? 'WhatsApp is not ready.');
        }
      });

  Future<void> _email() => _run(() async {
        final data = await _send(['email']);
        final result = _resultFor(data, 'email');
        if (!mounted) return;
        showSnack(
          context,
          result?['queued'] == true
              ? 'Pass email is being sent to ${_appt.visitorEmail ?? 'visitor'}.'
              : result?['sent'] == true
              ? 'Pass emailed to ${_appt.visitorEmail ?? 'visitor'}.'
              : result?['reason']?.toString() ?? 'Email could not be sent.',
        );
      });

  Future<void> _copyLink() => _run(() async {
        final data = await _send(['whatsapp']);
        final link = data['passUrl']?.toString() ??
            _resultFor(data, 'whatsapp')?['passUrl']?.toString();
        if (link == null || link.isEmpty) {
          if (mounted) showSnack(context, 'Pass link is not ready.');
          return;
        }
        await Clipboard.setData(ClipboardData(text: link));
        if (mounted) showSnack(context, 'Pass link copied.');
      });

  Future<void> _downloadQr() => _run(() async {
        await downloadAndShare(
          Endpoints.passQrPng(_appt.id),
          filename: 'inaai-pass-${_appt.passCode ?? _appt.id}.png',
          mimeType: 'image/png',
        );
      });

  Future<void> _share() async {
    final code = _appt.passCode ?? '';
    await Share.share(
      'Visitor pass for ${_appt.visitorName}'
      '${_appt.purpose != null ? ' — ${_appt.purpose}' : ''}'
      '${code.isNotEmpty ? '\nPass code: $code' : ''}',
    );
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Cancel appointment?'),
        content: Text(
            '${_appt.visitorName} will no longer be able to use this pass.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Keep')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Cancel appointment',
                  style: TextStyle(color: AppColors.red))),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() async {
      await ApiClient.instance.patch(Endpoints.appointmentCancel(_appt.id));
      if (mounted) {
        showSnack(context, 'Appointment cancelled.');
        Navigator.pop(context, true);
      }
    });
  }

  Future<void> _remind() => _run(() async {
        final data =
            await ApiClient.instance.post(Endpoints.appointmentRemind(_appt.id));
        if (!mounted) return;
        final sent = data is Map && data['sent'] == true;
        showSnack(
            context,
            sent
                ? 'Reminder emailed.'
                : (data is Map
                        ? data['reason']?.toString()
                        : null) ??
                    'Reminder could not be sent.');
      });

  Future<void> _noShow() => _run(() async {
        await ApiClient.instance.patch(Endpoints.appointmentNoShow(_appt.id));
        await _refresh();
        if (mounted) showSnack(context, 'Marked as no show.');
      });

  Widget _row(String label, String? value) {
    if (value == null || value.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 104,
            child: Text(label,
                style: const TextStyle(color: AppColors.grey, fontSize: 13)),
          ),
          Expanded(
            child: Text(value,
                style: const TextStyle(fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Widget _action(IconData icon, String label, VoidCallback? onTap) {
    return Expanded(
      child: InkWell(
        onTap: _busy ? null : onTap,
        borderRadius: BorderRadius.circular(20),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: AppColors.line),
          ),
          child: Column(
            children: [
              Icon(icon, size: 21),
              const SizedBox(height: 6),
              Text(label,
                  style: const TextStyle(
                      fontSize: 12, fontWeight: FontWeight.w700)),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final features = Session.user?.features ?? const PlanFeatures();
    final children = <Widget>[
      Row(
        children: [
          Expanded(
            child: Text(_appt.visitorName,
                style: Theme.of(context).textTheme.headlineMedium),
          ),
          StatusDotBadge(status: _appt.status),
        ],
      ),
      const SizedBox(height: 18),
      PremiumCard(
        black: true,
        child: Column(
          children: [
            if ((_appt.passCode ?? '').isNotEmpty) ...[
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(22),
                ),
                child: QrImageView(
                  data: _appt.passCode!,
                  size: 168,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 14),
              Text(_appt.passCode!,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4)),
              const SizedBox(height: 4),
              const Text('Present this pass at reception',
                  style: TextStyle(color: Colors.white60, fontSize: 12)),
              const SizedBox(height: 12),
              const PoweredByInaai(onDark: true),
            ] else
              const Text('Pass not generated yet',
                  style: TextStyle(color: Colors.white70)),
          ],
        ),
      ),
      const SizedBox(height: 16),
      PremiumCard(
        child: Column(
          children: [
            _row('Purpose', _appt.purpose),
            _row('Date', _appt.dateLabel),
            _row('Time', _appt.timeLabel),
            _row('Phone', _appt.visitorPhone),
            _row('Email', _appt.visitorEmail),
            _row('Business', _appt.businessName),
            _row('Notes', _appt.notes),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Row(
        children: [
          _action(Icons.chat_rounded, 'WhatsApp', _whatsapp),
          const SizedBox(width: 10),
          _action(Icons.mail_rounded, 'Email', _email),
          const SizedBox(width: 10),
          _action(Icons.download_rounded, 'Download', _downloadQr),
          const SizedBox(width: 10),
          _action(Icons.ios_share_rounded, 'Share', _share),
        ],
      ),
      const SizedBox(height: 6),
      Center(
        child: TextButton.icon(
          onPressed: _busy ? null : _copyLink,
          icon: const Icon(Icons.link_rounded, size: 18),
          label: const Text('Copy pass link',
              style: TextStyle(fontWeight: FontWeight.w700)),
          style: TextButton.styleFrom(foregroundColor: AppColors.black),
        ),
      ),
      if (_appt.isUpcoming && features.reminders) ...[
        const SizedBox(height: 12),
        PremiumButton(
            label: 'Send reminder', loading: _busy, onPressed: _remind),
      ],
      if (_appt.isUpcoming && _appt.isPast && features.noShowTracking) ...[
        const SizedBox(height: 12),
        OutlinedButton(
          onPressed: _busy ? null : _noShow,
          style: OutlinedButton.styleFrom(
            minimumSize: const Size.fromHeight(54),
            shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28)),
          ),
          child: const Text('Mark no-show'),
        ),
      ],
      if (_appt.isUpcoming) ...[
        const SizedBox(height: 12),
        TextButton(
          onPressed: _busy ? null : _cancel,
          child: const Text('Cancel appointment',
              style: TextStyle(color: AppColors.red)),
        ),
      ],
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('Appointment',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          children: children.staggered(),
        ),
      ),
    );
  }
}
