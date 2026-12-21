import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// In-app Chapa hosted checkout opened inside MediConnect.
///
/// The page is loaded from the URL returned by the MediConnect backend.
/// A return URL or close action pops this screen; payment status is
/// verified by the caller through the backend, never from this screen.
class PaymentCheckoutWebViewScreen extends StatefulWidget {
  const PaymentCheckoutWebViewScreen({
    super.key,
    required this.checkoutUrl,
  });

  final String checkoutUrl;

  @override
  State<PaymentCheckoutWebViewScreen> createState() =>
      _PaymentCheckoutWebViewScreenState();
}

class _PaymentCheckoutWebViewScreenState
    extends State<PaymentCheckoutWebViewScreen> {
  late final WebViewController _controller;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setNavigationDelegate(
        NavigationDelegate(
          onPageStarted: (_) {
            if (mounted) setState(() => _loading = true);
          },
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onWebResourceError: (_) {
            if (mounted) setState(() => _loading = false);
          },
          onNavigationRequest: (request) {
            final url = request.url.toLowerCase();
            if (url.startsWith('mediconnect://') ||
                url.contains('payment-result') ||
                url.contains('/payments/chapa/callback') ||
                url.contains('/payments/chapa/webhook')) {
              // Stop the WebView from following the return URL; the caller
              // verifies the payment with the backend.
              if (mounted) Navigator.of(context).pop(true);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      )
      ..loadRequest(Uri.parse(widget.checkoutUrl));
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'Chapa checkout',
          style: t.titleMedium,
        ),
        leading: IconButton(
          icon: const Icon(Icons.close),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(false),
        ),
      ),
      body: Stack(
        children: [
          WebViewWidget(controller: _controller),
          if (_loading)
            const Center(child: CircularProgressIndicator()),
        ],
      ),
    );
  }
}
