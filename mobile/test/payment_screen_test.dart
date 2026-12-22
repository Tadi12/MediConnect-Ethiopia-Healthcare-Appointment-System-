import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:mediconnect_mobile/core/l10n/app_strings.dart';
import 'package:mediconnect_mobile/design/theme.dart';
import 'package:mediconnect_mobile/features/booking/data/payment_api_client.dart';
import 'package:mediconnect_mobile/features/booking/domain/booking_models.dart';
import 'package:mediconnect_mobile/features/booking/presentation/payment_screen.dart';

class _FakePaymentGateway implements PaymentGateway {
  String? initiatedProvider;
  String verifyStatus = 'SUCCEEDED';
  bool verifyThrows = false;
  List<String> verifyStatuses = [];

  @override
  Future<PaymentItem> initiatePayment({
    required String accessToken,
    required String appointmentId,
    required String provider,
  }) async {
    initiatedProvider = provider;
    return PaymentItem(
      paymentId: 'p1',
      appointmentId: appointmentId,
      provider: 'CHAPA',
      amountEtb: 500,
      status: 'PENDING',
      providerRef: 'mc-test-ref-1',
      checkoutUrl: 'https://checkout.chapa.co/test/checkout-1',
    );
  }

  @override
  Future<PaymentItem?> getPaymentStatus({
    required String accessToken,
    required String appointmentId,
  }) async {
    return PaymentItem(
      paymentId: 'p1',
      appointmentId: appointmentId,
      provider: 'CHAPA',
      amountEtb: 500,
      status: verifyStatus,
      providerRef: 'mc-test-ref-1',
      paidAt: '2026-12-15T10:00:00Z',
    );
  }
  @override
  Future<PaymentItem> verifyPayment({
    required String accessToken,
    required String paymentId,
  }) async {
    if (verifyThrows) {
      throw Exception('Could not verify payment status.');
    }
    final status = verifyStatuses.isNotEmpty
        ? verifyStatuses.removeAt(0)
        : verifyStatus;
    return PaymentItem(
      paymentId: paymentId,
      appointmentId: 'a1',
      provider: 'CHAPA',
      amountEtb: 500,
      status: status,
      providerRef: 'mc-test-ref-1',
      paidAt: status == 'SUCCEEDED' ? '2026-12-15T10:00:00Z' : null,
    );
  }
}

Widget _wrap(Widget child) {
  return BlocProvider(
    create: (_) => AppSettingsCubit(),
    child: MaterialApp(theme: AppTheme.light, home: child),
  );
}

void main() {
  test('AppointmentItem parses deposit fields and computes needsDeposit', () {
    final item = AppointmentItem.fromJson({
      'appointmentId': 'a1',
      'referenceCode': 'MC-1',
      'doctorId': 'd1',
      'facilityId': 'f1',
      'appointmentDate': '2026-12-20',
      'startTime': '09:00',
      'endTime': '09:30',
      'status': 'Pending',
      'approvalPolicy': 'AUTO_CONFIRM',
      'depositRequired': true,
      'depositAmountEtb': 500,
      'depositPaid': false,
    });
    expect(item.depositRequired, isTrue);
    expect(item.depositAmountEtb, 500.0);
    expect(item.needsDeposit, isTrue);

    final paid = AppointmentItem.fromJson({
      'appointmentId': 'a2',
      'referenceCode': 'MC-2',
      'doctorId': 'd1',
      'facilityId': 'f1',
      'appointmentDate': '2026-12-20',
      'startTime': '09:00',
      'endTime': '09:30',
      'status': 'Pending',
      'approvalPolicy': 'AUTO_CONFIRM',
      'depositRequired': true,
      'depositAmountEtb': 500,
      'depositPaid': true,
    });
    expect(paid.needsDeposit, isFalse);
  });

  test('PaymentApiClient initiates and reads status', () async {
    final client = PaymentApiClient(
      baseUrl: 'https://api.example/v1',
      client: MockClient((request) async {
        if (request.method == 'POST') {
          expect(request.url.path, '/v1/appointments/a1/payments');
          expect(jsonDecode(request.body), {'provider': 'TELEBIRR'});
          return http.Response(
            jsonEncode({
              'paymentId': 'p1',
              'appointmentId': 'a1',
              'provider': 'CHAPA',
              'amountEtb': 500,
              'status': 'PENDING',
              'providerRef': 'mc-test-ref-1',
              'checkoutUrl': 'https://checkout.chapa.co/test/checkout-1',
            }),
            201,
          );
        }
        return http.Response(
          jsonEncode({
            'paymentId': 'p1',
            'appointmentId': 'a1',
            'provider': 'CHAPA',
            'amountEtb': 500,
            'status': 'SUCCEEDED',
          }),
          200,
        );
      }),
    );

    final initiated = await client.initiatePayment(
      accessToken: 'token',
      appointmentId: 'a1',
      provider: 'TELEBIRR',
    );
    expect(initiated.status, 'PENDING');
    expect(initiated.checkoutUrl, 'https://checkout.chapa.co/test/checkout-1');

    final status = await client.getPaymentStatus(
      accessToken: 'token',
      appointmentId: 'a1',
    );
    expect(status?.isSucceeded, isTrue);
  });

  testWidgets('payment screen pays, opens checkout, and shows success', (
    tester,
  ) async {
    final gateway = _FakePaymentGateway();
    Uri? openedUrl;

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        PaymentScreen(
          accessToken: 'token',
          appointmentId: 'a1',
          amountEtb: 500,
          referenceCode: 'MC-ABCD1234',
          api: gateway,
          openExternalUrl: (url) async {
            openedUrl = url;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('500 ETB'), findsOneWidget);
    expect(find.text('pay with chapa'), findsOneWidget);

    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();

    expect(gateway.initiatedProvider, 'CHAPA');
    expect(openedUrl.toString(), 'https://checkout.chapa.co/test/checkout-1');
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(find.text('Pay now'), findsNothing);
    expect(find.text('Close'), findsOneWidget);
  });

  testWidgets('late verification retry shows success without reopening checkout', (
    tester,
  ) async {
    final gateway = _FakePaymentGateway();
    // First checkout: verification stays pending for all four attempts.
    gateway.verifyStatuses = [
      'PENDING',
      'PENDING',
      'PENDING',
      'PENDING',
      'SUCCEEDED',
    ];
    var openCount = 0;

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        PaymentScreen(
          accessToken: 'token',
          appointmentId: 'a1',
          amountEtb: 500,
          referenceCode: 'MC-ABCD1234',
          api: gateway,
          openExternalUrl: (url) async {
            openCount += 1;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();
    expect(find.text('Pay now'), findsOneWidget);
    expect(openCount, 1);

    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();
    expect(find.text('Payment successful'), findsOneWidget);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(openCount, 1);
  });

  testWidgets('verification error does not reopen a used checkout', (
    tester,
  ) async {
    final gateway = _FakePaymentGateway();
    gateway.verifyStatus = 'PENDING';
    gateway.verifyThrows = true;
    var openCount = 0;

    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      _wrap(
        PaymentScreen(
          accessToken: 'token',
          appointmentId: 'a1',
          amountEtb: 500,
          referenceCode: 'MC-ABCD1234',
          api: gateway,
          openExternalUrl: (url) async {
            openCount += 1;
            return true;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();
    expect(find.text('Pay now'), findsOneWidget);
    expect(openCount, 1);

    await tester.tap(find.text('Pay now'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Could not verify payment status'), findsOneWidget);
    expect(openCount, 1);
  });
}
