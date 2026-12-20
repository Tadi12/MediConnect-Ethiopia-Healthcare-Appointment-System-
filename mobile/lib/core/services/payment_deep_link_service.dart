import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';

/// Parsed MediConnect payment return deep link.
class PaymentDeepLink {
  const PaymentDeepLink({required this.uri, this.txRef, this.errorMessage});

  final Uri uri;
  final String? txRef;
  final String? errorMessage;

  bool get isValid => txRef != null && errorMessage == null;
}

/// Validates `mediconnect://payment-result?tx_ref=...` links.
///
/// Any `status` query parameter is ignored. Payment status is always verified
/// by the backend, never from the deep link.
PaymentDeepLink? parsePaymentDeepLink(Uri uri) {
  final scheme = uri.scheme.toLowerCase();
  final host = uri.host.toLowerCase();
  if (scheme != 'mediconnect' || host != 'payment-result') return null;

  final raw =
      uri.queryParameters['tx_ref'] ??
      uri.queryParameters['trx_ref'] ??
      uri.queryParameters['reference'];
  final txRef = raw?.trim();
  if (txRef == null || txRef.isEmpty) {
    return PaymentDeepLink(
      uri: uri,
      errorMessage: 'This payment link is missing a transaction reference.',
    );
  }
  final safe = RegExp(r'^[A-Za-z0-9._:-]{1,160}$').hasMatch(txRef);
  if (!safe) {
    return PaymentDeepLink(
      uri: uri,
      errorMessage: 'This payment link has an invalid transaction reference.',
    );
  }
  return PaymentDeepLink(uri: uri, txRef: txRef);
}

abstract class PaymentDeepLinkSource {
  Future<Uri?> getInitialLink();
  Stream<Uri> get uriLinkStream;
}

class AppLinksPaymentDeepLinkSource implements PaymentDeepLinkSource {
  AppLinksPaymentDeepLinkSource({AppLinks? appLinks})
    : _appLinks = appLinks ?? AppLinks();

  final AppLinks _appLinks;

  @override
  Future<Uri?> getInitialLink() => _appLinks.getInitialLink();

  @override
  Stream<Uri> get uriLinkStream => _appLinks.uriLinkStream;
}

/// Lets screens refresh appointment data after a deep-link verification.
class PaymentResultSignal {
  static final ValueNotifier<int> revision = ValueNotifier<int>(0);

  static void notifyPaymentUpdated() {
    revision.value++;
  }
}
