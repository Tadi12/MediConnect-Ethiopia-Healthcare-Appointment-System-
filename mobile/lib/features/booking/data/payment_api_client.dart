import 'dart:convert';

import 'package:http/http.dart' as http;

import '../../../core/config/api_config.dart';

class PaymentItem {
  const PaymentItem({
    required this.paymentId,
    required this.appointmentId,
    required this.provider,
    required this.amountEtb,
    required this.status,
    this.providerRef,
    this.checkoutUrl,
    this.paidAt,
    this.txRef,
    this.chapaRef,
    this.currency,
    this.paymentMethod,
    this.verifiedAt,
    this.appointmentReference,
  });

  final String paymentId;
  final String appointmentId;
  final String provider;
  final double amountEtb;
  final String status;
  final String? providerRef;
  final String? checkoutUrl;
  final String? paidAt;
  final String? txRef;
  final String? chapaRef;
  final String? currency;
  final String? paymentMethod;
  final String? verifiedAt;
  final String? appointmentReference;

  bool get isSucceeded => status == 'SUCCEEDED';

  factory PaymentItem.fromJson(Map<String, dynamic> json) {
    return PaymentItem(
      paymentId: (json['paymentId'] as String?) ?? '',
      appointmentId: (json['appointmentId'] as String?) ?? '',
      provider: (json['provider'] as String?) ?? 'CHAPA',
      amountEtb: (json['amountEtb'] as num?)?.toDouble() ?? 0,
      status: (json['status'] as String?) ?? 'CREATED',
      providerRef: json['providerRef'] as String?,
      checkoutUrl: json['checkoutUrl'] as String?,
      paidAt: json['paidAt'] as String?,
      txRef: json['txRef'] as String?,
      chapaRef: json['chapaRef'] as String?,
      currency: json['currency'] as String?,
      paymentMethod: json['paymentMethod'] as String?,
      verifiedAt: json['verifiedAt'] as String?,
      appointmentReference: json['appointmentReference'] as String?,
    );
  }
}

abstract class PaymentGateway {
  Future<PaymentItem> initiatePayment({
    required String accessToken,
    required String appointmentId,
    required String provider,
  });

  Future<PaymentItem?> getPaymentStatus({
    required String accessToken,
    required String appointmentId,
  });

  Future<PaymentItem> verifyPayment({
    required String accessToken,
    required String paymentId,
  });
}

/// Chapa transaction verification by transaction reference (from deep links).
abstract class ChapaPaymentGateway {
  Future<PaymentItem> verifyChapaTransaction({
    required String accessToken,
    required String txRef,
  });
}

class PaymentApiClient implements PaymentGateway, ChapaPaymentGateway {
  PaymentApiClient({http.Client? client, String? baseUrl})
    : _client = client ?? http.Client(),
      _baseUrl = baseUrl ?? ApiConfig.baseUrl;

  final http.Client _client;
  final String _baseUrl;

  @override
  Future<PaymentItem> initiatePayment({
    required String accessToken,
    required String appointmentId,
    required String provider,
  }) async {
    final isChapa = provider.toUpperCase() == 'CHAPA';
    final uri = isChapa
        ? Uri.parse('$_baseUrl/payments/chapa/initialize')
        : Uri.parse('$_baseUrl/appointments/$appointmentId/payments');
    final body = isChapa
        ? jsonEncode({'appointmentId': appointmentId})
        : jsonEncode({'provider': provider});
    http.Response res;
    try {
      res = await _client.post(
        uri,
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $accessToken',
        },
        body: body,
      );
    } catch (error) {
      throw Exception('Could not start payment. Check your connection and try again.');
    }
    Map<String, dynamic> data = <String, dynamic>{};
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map<String, dynamic>) {
        data = decoded;
      }
    } catch (_) {
      // Non-JSON response (for example an HTML error page).
    }
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ??
            (data['message'] as String?) ??
            'Could not start payment.',
      );
    }
    if (data.isEmpty) {
      throw Exception('Could not start payment. Check your connection and try again.');
    }
    return PaymentItem.fromJson(data);
  }

  @override
  Future<PaymentItem> verifyPayment({
    required String accessToken,
    required String paymentId,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/payments/$paymentId/verify'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not verify payment status.',
      );
    }
    return PaymentItem.fromJson(data);
  }

  @override
  Future<PaymentItem> verifyChapaTransaction({
    required String accessToken,
    required String txRef,
  }) async {
    final res = await _client.get(
      Uri.parse(
        '$_baseUrl/payments/chapa/verify/${Uri.encodeComponent(txRef)}',
      ),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw Exception(
        (data['error'] as String?) ?? 'Could not verify payment status.',
      );
    }
    return PaymentItem.fromJson(data);
  }

  @override
  Future<PaymentItem?> getPaymentStatus({
    required String accessToken,
    required String appointmentId,
  }) async {
    final res = await _client.get(
      Uri.parse('$_baseUrl/appointments/$appointmentId/payment'),
      headers: {'Authorization': 'Bearer $accessToken'},
    );
    if (res.statusCode != 200) {
      throw Exception('Could not load payment status.');
    }
    final data = jsonDecode(res.body) as Map<String, dynamic>;
    final payment = data['payment'];
    if (payment == null && data.containsKey('payment')) {
      return null;
    }
    if (payment is Map<String, dynamic>) {
      return PaymentItem.fromJson(payment);
    }
    return PaymentItem.fromJson(data);
  }
}
