import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';
import 'appointment_model.dart';

class CreateAppointmentScreen extends StatefulWidget {
  const CreateAppointmentScreen({super.key});

  @override
  State<CreateAppointmentScreen> createState() =>
      _CreateAppointmentScreenState();
}

class _CreateAppointmentScreenState extends State<CreateAppointmentScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _purpose = TextEditingController();
  final _notes = TextEditingController();
  DateTime _when = DateTime.now().add(const Duration(hours: 1));
  bool _saving = false;

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _purpose, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _when,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_when),
    );
    if (time == null) return;
    setState(() => _when = DateTime(
        date.year, date.month, date.day, time.hour, time.minute));
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    final businessId = Session.user?.businessId;
    if (businessId == null) {
      showSnack(context, 'Set up your business first.');
      return;
    }
    setState(() => _saving = true);
    try {
      final data = await ApiClient.instance.post(Endpoints.appointments, {
        'businessId': businessId,
        'visitorName': _name.text.trim(),
        'visitorPhone': normalizeIndianPhone(_phone.text),
        if (_email.text.trim().isNotEmpty)
          'visitorEmail': _email.text.trim(),
        if (_purpose.text.trim().isNotEmpty) 'purpose': _purpose.text.trim(),
        'scheduledAt': _when.toUtc().toIso8601String(),
        if (_notes.text.trim().isNotEmpty) 'notes': _notes.text.trim(),
      });
      final appt = data is Map
          ? Appointment.fromJson(Map<String, dynamic>.from(data))
          : null;
      if (!mounted) return;
      await _showSuccess(appt);
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _showSuccess(Appointment? appt) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => Container(
        margin: const EdgeInsets.all(14),
        padding: const EdgeInsets.fromLTRB(24, 26, 24, 24),
        decoration: BoxDecoration(
          color: AppColors.black,
          borderRadius: BorderRadius.circular(32),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 58,
              height: 58,
              decoration: const BoxDecoration(
                  color: AppColors.yellow, shape: BoxShape.circle),
              child: const Icon(Icons.check_rounded,
                  size: 30, color: AppColors.black),
            ),
            const SizedBox(height: 16),
            const Text('Pass created',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(
              '${_name.text.trim()} · ${DateFormat('d MMM, h:mm a').format(_when)}',
              style: const TextStyle(color: Colors.white60),
            ),
            if ((appt?.passCode ?? '').isNotEmpty) ...[
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20)),
                child: QrImageView(data: appt!.passCode!, size: 140),
              ),
              const SizedBox(height: 12),
              Text(appt.passCode!,
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 1.4)),
            ],
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: appt == null
                        ? null
                        : () async {
                            try {
                              final data = await ApiClient.instance.post(
                                Endpoints.passSend(appt.id),
                                {
                                  'channels': ['whatsapp']
                                },
                              );
                              String? url;
                              if (data is Map && data['results'] is List) {
                                for (final r in (data['results'] as List)
                                    .whereType<Map>()) {
                                  if (r['channel'] == 'whatsapp') {
                                    url = r['whatsappUrl']?.toString();
                                  }
                                }
                              }
                              if (url != null) {
                                await launchUrl(Uri.parse(url),
                                    mode: LaunchMode.externalApplication);
                              } else if (sheetContext.mounted) {
                                showSnack(sheetContext,
                                    'WhatsApp share is not available.');
                              }
                            } on ApiException catch (e) {
                              if (sheetContext.mounted) {
                                showSnack(sheetContext, e.message);
                              }
                            }
                          },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white30),
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26)),
                    ),
                    icon: const Icon(Icons.chat_rounded),
                    label: const Text('WhatsApp'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => Share.share(
                        'Visitor pass${appt?.passCode != null ? ' ${appt!.passCode}' : ''} for ${_name.text.trim()}'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.yellow,
                      foregroundColor: AppColors.black,
                      minimumSize: const Size.fromHeight(52),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(26)),
                    ),
                    icon: const Icon(Icons.ios_share_rounded),
                    label: const Text('Share'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextButton(
              onPressed: () => Navigator.pop(sheetContext),
              child: const Text('Done',
                  style: TextStyle(color: Colors.white70)),
            ),
            const SizedBox(height: 6),
            const PoweredByInaai(onDark: true),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fields = <Widget>[
      Text('New appointment',
          style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      const Text('Create a visitor pass in seconds.',
          style: TextStyle(color: AppColors.grey)),
      const SizedBox(height: 24),
      TextFormField(
        controller: _name,
        textCapitalization: TextCapitalization.words,
        decoration: const InputDecoration(labelText: 'Visitor name'),
        validator: (v) =>
            v == null || v.trim().isEmpty ? 'Enter visitor name' : null,
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _phone,
        keyboardType: TextInputType.phone,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly],
        decoration: const InputDecoration(
            labelText: 'Mobile number', prefixText: '+91 '),
        validator: (v) => isValidIndianPhone(v ?? '')
            ? null
            : 'Enter a valid 10-digit mobile number',
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _email,
        keyboardType: TextInputType.emailAddress,
        decoration: const InputDecoration(labelText: 'Email (optional)'),
        validator: (v) {
          final value = (v ?? '').trim();
          if (value.isEmpty) return null;
          return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value)
              ? null
              : 'Enter a valid email';
        },
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _purpose,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Purpose'),
      ),
      const SizedBox(height: 14),
      InkWell(
        onTap: _pickDate,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.line),
          ),
          child: Row(
            children: [
              const Icon(Icons.calendar_month_rounded),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  DateFormat('EEE, d MMM yyyy · h:mm a').format(_when),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
              ),
              const Icon(Icons.expand_more_rounded, color: AppColors.grey),
            ],
          ),
        ),
      ),
      const SizedBox(height: 14),
      TextFormField(
        controller: _notes,
        maxLines: 3,
        decoration: const InputDecoration(labelText: 'Notes (optional)'),
      ),
      const SizedBox(height: 24),
      PremiumButton(
          label: 'Create pass', loading: _saving, onPressed: _submit),
    ];

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
            children: fields.staggered(),
          ),
        ),
      ),
    );
  }
}
