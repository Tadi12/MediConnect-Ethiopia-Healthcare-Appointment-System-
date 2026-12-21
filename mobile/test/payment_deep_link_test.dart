import 'dart:convert';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/core/services/payment_deep_link_service.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/data/payment_api_client.dart';
import 'package:mediconnect_mobile/features/booking/presentation/payment_result_screen.dart';

class _FakeChapaGateway implements ChapaPaymentGateway {
  _FakeChapaGateway({this.item, this.error, this.delay});
  PaymentItem? item;
  Object? error;
  Duration? delay;
  int calls = 0;

  @override
  Future<PaymentItem> verifyChapaTransaction({
    required String accessToken,
    required String txRef,
  }) async {
    calls += 1;
    if (delay != null) await Future<void>.delayed(delay!);
    if (error != null) throw error!;
    return item!;
  }
}

PaymentItem _item(String status, {String txRef = 'mc-test-abc'}) {
  return PaymentItem(
    paymentId: 'p1',
    appointmentId: 'a1',
    appointmentReference: 'MC-2026-000999',
    provider: 'CHAPA',
    amountEtb: 500,
    status: status,
    txRef: txRef,
    paidAt: status == 'SUCCEEDED' ? '2026-12-20T10:00:00Z' : null,
  );
}

Widget _wrap(Widget child) {
  return BlocProvider(
    create: (_) => AppSettingsCubit(),
    child: MaterialApp(theme: AppTheme.light, home: child),
  );
}

void main() {
  group('parsePaymentDeepLink', () {
    test('accepts mediconnect payment-result links and ignores status', () {
      final link = parsePaymentDeepLink(
        Uri.parse(
          'mediconnect://payment-result?tx_ref=mc-test-123&status=success',
        ),
      );
      expect(link, isNotNull);
      expect(link!.isValid, isTrue);
      expect(link.txRef, 'mc-test-123');
    });

    test('accepts trx_ref query parameter', () {
      final link = parsePaymentDeepLink(
        Uri.parse('mediconnect://payment-result?trx_ref=mc-test-456'),
      );
      expect(link?.txRef, 'mc-test-456');
    });

    test('returns an error for a missing transaction reference', () {
      final link = parsePaymentDeepLink(
        Uri.parse('mediconnect://payment-result?status=success'),
      );
      expect(link, isNotNull);
      expect(link!.isValid, isFalse);
      expect(link.errorMessage, contains('missing'));
    });

    test('returns an error for an unsafe transaction reference', () {
      final link = parsePaymentDeepLink(
        Uri.parse('mediconnect://payment-result?tx_ref=../../etc/passwd'),
      );
      expect(link, isNotNull);
      expect(link!.isValid, isFalse);
      expect(link.errorMessage, contains('invalid'));
    });

    test('ignores unrelated links', () {
      expect(
        parsePaymentDeepLink(Uri.parse('https://example.com/payment-result')),
        isNull,
      );
      expect(
        parsePaymentDeepLink(Uri.parse('mediconnect://other?tx_ref=x')),
        isNull,
      );
    });
  });

  test('PaymentApiClient verifies Chapa transaction by reference', () async {
    final client = PaymentApiClient(
      baseUrl: 'https://api.example/api/v1',
      client: MockClient((request) async {
        expect(
          request.url.path,
          '/api/v1/payments/chapa/verify/mc-test-abc',
        );
        expect(request.headers['Authorization'], 'Bearer token');
        return http.Response(
          jsonEncode({
            'paymentId': 'p1',
            'appointmentId': 'a1',
            'appointmentReference': 'MC-2026-000999',
            'provider': 'CHAPA',
            'amountEtb': 500,
            'status': 'SUCCEEDED',
            'txRef': 'mc-test-abc',
            'verifiedAt': '2026-12-20T10:00:00Z',
            'paymentMethod': 'test',
          }),
          200,
        );
      }),
    );
    final result = await client.verifyChapaTransaction(
      accessToken: 'token',
      txRef: 'mc-test-abc',
    );
    expect(result.isSucceeded, isTrue);
    expect(result.txRef, 'mc-test-abc');
    expect(result.appointmentReference, 'MC-2026-000999');
    expect(result.paymentMethod, 'test');
  });

  group('PaymentResultScreen', () {
    testWidgets('shows loading, then successful verified payment', (
      tester,
    ) async {
      final gateway = _FakeChapaGateway(
        item: _item('SUCCEEDED'),
        delay: const Duration(milliseconds: 50),
      );
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            accessToken: 'token',
            txRef: 'mc-test-abc',
            api: gateway,
          ),
        ),
      );
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.textContaining('Verifying your payment'), findsOneWidget);

      await tester.pumpAndSettle();
      expect(find.text('Payment successful'), findsOneWidget);
      expect(find.byType(QrImageView), findsOneWidget);
      expect(find.textContaining('Reception will still review'), findsOneWidget);
      expect(find.text('mc-test-abc'), findsOneWidget);
      expect(find.text('MC-2026-000999'), findsOneWidget);
      expect(find.text('500 ETB'), findsOneWidget);
      expect(find.text('Return to appointment details'), findsOneWidget);
      expect(gateway.calls, 1);
    });

    testWidgets('shows pending state and lets the patient re-check', (
      tester,
    ) async {
      final gateway = _FakeChapaGateway(item: _item('PENDING'));
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            accessToken: 'token',
            txRef: 'mc-test-abc',
            api: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment pending'), findsOneWidget);
      expect(find.text('Check payment status'), findsOneWidget);
      expect(find.text('Retry payment'), findsNothing);

      gateway.item = _item('SUCCEEDED');
      await tester.tap(find.text('Check payment status'));
      await tester.pumpAndSettle();
      expect(find.text('Payment successful'), findsOneWidget);
      expect(gateway.calls, 2);
    });

    testWidgets('shows failed state with retry payment button', (
      tester,
    ) async {
      final gateway = _FakeChapaGateway(item: _item('FAILED'));
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            accessToken: 'token',
            txRef: 'mc-test-abc',
            api: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment failed'), findsOneWidget);
      expect(find.text('Retry payment'), findsOneWidget);
      expect(find.text('Return to appointment details'), findsOneWidget);
    });

    testWidgets('shows cancelled state', (tester) async {
      final gateway = _FakeChapaGateway(item: _item('CANCELLED'));
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            accessToken: 'token',
            txRef: 'mc-test-abc',
            api: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Payment cancelled'), findsOneWidget);
      expect(find.text('Retry payment'), findsOneWidget);
    });

    testWidgets('handles network failure and retries verification', (
      tester,
    ) async {
      final gateway = _FakeChapaGateway(error: Exception('Network down'));
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            accessToken: 'token',
            txRef: 'mc-test-abc',
            api: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Could not verify payment'), findsOneWidget);
      expect(find.text('Check payment status'), findsOneWidget);

      gateway.error = null;
      gateway.item = _item('SUCCEEDED');
      await tester.tap(find.text('Check payment status'));
      await tester.pumpAndSettle();
      expect(find.text('Payment successful'), findsOneWidget);
    });

    testWidgets('shows invalid link state without calling verification', (
      tester,
    ) async {
      final gateway = _FakeChapaGateway(item: _item('SUCCEEDED'));
      await tester.pumpWidget(
        _wrap(
          PaymentResultScreen(
            accessToken: 'token',
            txRef: '',
            linkError: 'This payment link is missing a transaction reference.',
            api: gateway,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Invalid payment link'), findsOneWidget);
      expect(gateway.calls, 0);
      expect(find.text('Return to appointment details'), findsOneWidget);
    });
  });
}
