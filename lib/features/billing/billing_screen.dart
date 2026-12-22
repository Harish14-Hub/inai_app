import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:razorpay_flutter/razorpay_flutter.dart';

import '../../core/api_client.dart';
import '../../core/endpoints.dart';
import '../../core/session.dart';
import '../../theme/app_theme.dart';
import '../../widgets/premium_widgets.dart';

/// Billing: current plan, monthly/yearly toggle, plan cards,
/// Razorpay checkout (create-order -> checkout -> verify), payment
/// history, priority-support badge when the plan includes it.
/// Prices always come from the server (finalPrice* after discount);
/// the app never sends an amount.
class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  final Razorpay _razorpay = Razorpay();
  bool _yearly = false;
  bool _loading = true;
  int? _buyingPlanId;
  String? _error;
  Map<String, dynamic>? _subscription;
  List<Map<String, dynamic>> _plans = const [];
  List<Map<String, dynamic>> _history = const [];

  @override
  void initState() {
    super.initState();
    _razorpay.on(Razorpay.EVENT_PAYMENT_SUCCESS, _onPaymentSuccess);
    _razorpay.on(Razorpay.EVENT_PAYMENT_ERROR, _onPaymentError);
    _razorpay.on(Razorpay.EVENT_EXTERNAL_WALLET, _onExternalWallet);
    _load();
  }

  @override
  void dispose() {
    _razorpay.clear();
    super.dispose();
  }

  List<Map<String, dynamic>> _list(dynamic value) => value is List
      ? value
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList()
      : const [];

  Future<void> _load() async {
    try {
      final results = await Future.wait<dynamic>([
        ApiClient.instance.get(Endpoints.billingSubscription),
        ApiClient.instance.get(Endpoints.billingPlans),
        ApiClient.instance.get(Endpoints.billingHistory),
      ]);
      if (!mounted) return;
      setState(() {
        _subscription = results[0] is Map
            ? Map<String, dynamic>.from(results[0] as Map)
            : null;
        _plans = _list(results[1]);
        _history = _list(results[2]);
        _loading = false;
        _error = null;
        // Start the toggle on the cycle the owner is already on.
        if (_subscription?['billingCycle'] == 'YEARLY') _yearly = true;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = e.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Something went wrong. Please try again.';
        });
      }
    }
  }

  Map<String, dynamic>? get _currentPlan => _subscription?['plan'] is Map
      ? Map<String, dynamic>.from(_subscription!['plan'] as Map)
      : null;

  bool get _hasPriority {
    final features = _currentPlan?['features'];
    if (features is Map && features['hasPrioritySupport'] == true) {
      return true;
    }
    return Session.user?.features.prioritySupport ?? false;
  }

  String _money(dynamic value) {
    final amount = (value as num?)?.toDouble() ?? 0;
    return '₹${NumberFormat.decimalPattern('en_IN').format(amount.round())}';
  }

  String _date(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    return date == null
        ? ''
        : DateFormat('d MMM yyyy').format(date.toLocal());
  }

  Future<void> _buy(Map<String, dynamic> plan) async {
    final planId = (plan['id'] as num?)?.toInt();
    if (planId == null) return;
    if (kIsWeb) {
      // razorpay_flutter has no web implementation; checkout is mobile-only.
      showSnack(context, 'Plan payment opens in the mobile app.');
      return;
    }
    setState(() => _buyingPlanId = planId);
    try {
      final data = await ApiClient.instance.post(Endpoints.billingCreateOrder, {
        'planId': planId,
        'billingCycle': _yearly ? 'YEARLY' : 'MONTHLY',
      });
      final order = Map<String, dynamic>.from(data as Map);
      final customer = order['customer'] is Map
          ? Map<String, dynamic>.from(order['customer'] as Map)
          : <String, dynamic>{};
      _razorpay.open(<String, dynamic>{
        'key': order['keyId'],
        'amount': order['amountInPaise'],
        'currency': order['currency'] ?? 'INR',
        'name': 'inaai',
        'description':
            '${plan['name']} plan · ${_yearly ? 'Yearly' : 'Monthly'}',
        'order_id': order['orderId'],
        'prefill': <String, dynamic>{
          if (customer['name'] != null) 'name': customer['name'],
          if (customer['email'] != null) 'email': customer['email'],
          if (customer['phone'] != null) 'contact': customer['phone'],
        },
        'theme': <String, dynamic>{'color': '#FFD60A'},
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() => _buyingPlanId = null);
        showSnack(context, e.message);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _buyingPlanId = null);
        showSnack(context, 'Payment could not be opened on this device.');
      }
    }
  }

  Future<void> _onPaymentSuccess(PaymentSuccessResponse response) async {
    try {
      await ApiClient.instance.post(Endpoints.billingVerify, {
        'razorpay_order_id': response.orderId,
        'razorpay_payment_id': response.paymentId,
        'razorpay_signature': response.signature,
      });
      await Session.refresh();
      await _load();
      if (mounted) showSnack(context, 'Payment successful. Plan is active.');
    } on ApiException catch (e) {
      if (mounted) showSnack(context, e.message);
    } finally {
      if (mounted) setState(() => _buyingPlanId = null);
    }
  }

  void _onPaymentError(PaymentFailureResponse response) {
    if (!mounted) return;
    setState(() => _buyingPlanId = null);
    showSnack(context, response.message ?? 'Payment was not completed.');
  }

  void _onExternalWallet(ExternalWalletResponse response) {
    if (mounted) {
      setState(() => _buyingPlanId = null);
      showSnack(context, 'Complete the payment in ${response.walletName}.');
    }
  }

  Widget _pill(String label, {bool yellow = true}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: yellow ? AppColors.yellow : AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );
  }

  Widget _planCard(Map<String, dynamic> plan) {
    final popular = plan['isPopular'] == true;
    final current = _currentPlan?['id'] == plan['id'];
    final isFree = plan['code']?.toString().toUpperCase() == 'FREE';
    final price =
        _yearly ? plan['finalPriceYearly'] : plan['finalPriceMonthly'];
    final original = _yearly ? plan['priceYearly'] : plan['priceMonthly'];
    final discount = ((_yearly
                ? plan['discountYearlyPercent']
                : plan['discountMonthlyPercent']) as num?)
            ?.toInt() ??
        0;
    // No duplicate feature lines, ever.
    final seen = <String>{};
    final features = <String>[];
    for (final raw in (plan['featureList'] as List? ?? const [])) {
      final line = raw.toString().trim();
      if (line.isEmpty || !seen.add(line.toLowerCase())) continue;
      features.add(line);
    }
    final planFeatures = plan['features'] is Map
        ? Map<String, dynamic>.from(plan['features'] as Map)
        : const <String, dynamic>{};
    final fg = popular ? Colors.white : AppColors.ink;
    final muted = popular ? Colors.white60 : AppColors.grey;

    return PremiumCard(
      black: popular,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  plan['name']?.toString() ?? 'Plan',
                  style: TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: fg,
                  ),
                ),
              ),
              if (current)
                _pill('Current plan')
              else if (plan['badge']?.toString().trim().isNotEmpty == true)
                _pill(plan['badge'].toString(), yellow: popular),
            ],
          ),
          if (plan['description']?.toString().trim().isNotEmpty == true) ...[
            const SizedBox(height: 5),
            Text(plan['description'].toString(),
                style: TextStyle(color: muted)),
          ],
          const SizedBox(height: 18),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _money(price),
                style: TextStyle(
                  fontSize: 38,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  color: popular ? AppColors.yellow : AppColors.ink,
                ),
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 7),
                child: Text(_yearly ? '/ year' : '/ month',
                    style: TextStyle(color: muted)),
              ),
              if (discount > 0) ...[
                const SizedBox(width: 10),
                Padding(
                  padding: const EdgeInsets.only(bottom: 7),
                  child: Text(
                    _money(original),
                    style: TextStyle(
                      color: muted,
                      decoration: TextDecoration.lineThrough,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Padding(
                  padding: const EdgeInsets.only(bottom: 5),
                  child: _pill('$discount% off'),
                ),
              ],
            ],
          ),
          if (planFeatures['hasPrioritySupport'] == true) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Icon(Icons.support_agent_rounded,
                    size: 18,
                    color: popular ? AppColors.yellow : AppColors.black),
                const SizedBox(width: 8),
                Text(
                  'Priority support included',
                  style: TextStyle(color: fg, fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          for (final feature in features)
            Padding(
              padding: const EdgeInsets.only(bottom: 9),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    size: 18,
                    color: popular ? AppColors.yellow : AppColors.black,
                  ),
                  const SizedBox(width: 9),
                  Expanded(child: Text(feature, style: TextStyle(color: fg))),
                ],
              ),
            ),
          const SizedBox(height: 12),
          if (current && isFree)
            const PremiumButton(
                label: 'Active', onPressed: null)
          else if (current)
            PremiumButton(
              label: 'Renew plan',
              yellow: popular,
              loading: _buyingPlanId == plan['id'],
              onPressed: () => _buy(plan),
            )
          else if (!isFree)
            PremiumButton(
              label: 'Buy ${plan['name']}',
              yellow: popular,
              loading: _buyingPlanId == plan['id'],
              onPressed: () => _buy(plan),
            ),
        ],
      ),
    );
  }

  Widget _currentPlanCard() {
    final end = _date(_subscription?['currentPeriodEnd']);
    final used = (_subscription?['appointmentsUsed'] as num?)?.toInt() ?? 0;
    final limit = (_subscription?['appointmentsLimit'] as num?)?.toInt();
    final remaining =
        (_subscription?['appointmentsRemaining'] as num?)?.toInt();
    final cycle = _subscription?['billingCycle']?.toString();
    final status = _subscription?['status']?.toString();
    return PremiumCard(
      black: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'CURRENT PLAN',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 11,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (_hasPriority) _pill('Priority support'),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            _currentPlan?['name']?.toString() ?? 'Free',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 32,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            <String>[
              if (cycle != null)
                cycle == 'YEARLY' ? 'Yearly billing' : 'Monthly billing',
              if (end.isNotEmpty) 'Until $end',
              if (status != null && status != 'ACTIVE') status,
            ].join('  ·  '),
            style: const TextStyle(color: Colors.white60),
          ),
          const SizedBox(height: 16),
          Text(
            limit == -1
                ? '$used appointments used · Unlimited'
                : '$used of ${limit ?? 0} appointments used'
                    '${remaining != null ? ' · $remaining left' : ''}',
            style: const TextStyle(
                color: Colors.white, fontWeight: FontWeight.w700),
          ),
          if (limit != null && limit > 0) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: LinearProgressIndicator(
                value: (used / limit).clamp(0.0, 1.0),
                minHeight: 8,
                backgroundColor: Colors.white24,
                color: AppColors.yellow,
              ),
            ),
          ],
          if (_hasPriority) ...[
            const SizedBox(height: 14),
            const Row(
              children: [
                Icon(Icons.support_agent_rounded,
                    color: AppColors.yellow, size: 19),
                SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Priority support is active on your plan.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: AppColors.black,
        title: const Text('Billing',
            style: TextStyle(fontWeight: FontWeight.w800)),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _load,
          color: AppColors.black,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
            children: [
              if (_loading)
                const Column(children: [
                  ShimmerBox(height: 150),
                  SizedBox(height: 12),
                  ShimmerBox(height: 260),
                ])
              else if (_error != null)
                EmptyState(
                  icon: Icons.cloud_off_rounded,
                  title: "Can't load billing",
                  message: _error!,
                  actionLabel: 'Retry',
                  onAction: _load,
                )
              else ...[
                _currentPlanCard(),
                const SizedBox(height: 22),
                Container(
                  padding: const EdgeInsets.all(5),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(28),
                    border: Border.all(color: AppColors.line),
                  ),
                  child: Row(
                    children: [
                      for (final yearly in const <bool>[false, true])
                        Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _yearly = yearly),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 280),
                              padding:
                                  const EdgeInsets.symmetric(vertical: 12),
                              decoration: BoxDecoration(
                                color: _yearly == yearly
                                    ? AppColors.black
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(24),
                              ),
                              alignment: Alignment.center,
                              child: Text(
                                yearly ? 'Yearly' : 'Monthly',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: _yearly == yearly
                                      ? AppColors.yellow
                                      : AppColors.grey,
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                for (final plan in _plans) ...[
                  _planCard(plan),
                  const SizedBox(height: 14),
                ],
                const SizedBox(height: 12),
                const SectionHeader(title: 'Payment history'),
                const SizedBox(height: 14),
                if (_history.isEmpty)
                  const Text('No payments yet.',
                      style: TextStyle(color: AppColors.grey))
                else
                  for (final payment in _history) ...[
                    PremiumCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '${(payment['plan'] as Map?)?['name'] ?? 'Plan'} · ${payment['billingCycle'] == 'YEARLY' ? 'Yearly' : 'Monthly'}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  <String>[
                                    _date(payment['paidAt'] ??
                                        payment['createdAt']),
                                    if (payment['method'] != null)
                                      payment['method'].toString(),
                                    if (((payment['discountAmount'] as num?)
                                                ?.toDouble() ??
                                            0) >
                                        0)
                                      'Saved ${_money(payment['discountAmount'])}',
                                  ].where((s) => s.isNotEmpty).join(' · '),
                                  style: const TextStyle(
                                      color: AppColors.grey, fontSize: 12),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(_money(payment['amount']),
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800)),
                              const SizedBox(height: 5),
                              StatusDotBadge(
                                  status:
                                      payment['status']?.toString() ?? ''),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
              ],
            ].staggered(),
          ),
        ),
      ),
    );
  }
}
