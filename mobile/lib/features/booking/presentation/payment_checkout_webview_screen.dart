import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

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
  bool _completionHandled = false;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setOnConsoleMessage((JavaScriptConsoleMessage message) {
        debugPrint('Chapa checkout console ${message.level.name}: ${message.message}');
      })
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
            // Only the actual completion deep link or the backend callback
            // URL may close the checkout. Intermediate Chapa pages, test
            // authentication pages, and redirects must keep loading.
            if (_isCompletionUrl(request.url) && !_completionHandled) {
              _completionHandled = true;
              if (mounted) Navigator.of(context).pop(true);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
        ),
      );
    _configureAndLoad();
  }

  /// True only for the MediConnect payment-result deep link or the exact
  /// backend callback path. Substring matches are intentionally avoided so
  /// Chapa pages that merely mention these terms do not close the WebView.
  bool _isCompletionUrl(String rawUrl) {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null) return false;
    final scheme = uri.scheme.toLowerCase();
    if (scheme == 'mediconnect') {
      // mediconnect://payment-result?tx_ref=...
      return uri.host.toLowerCase() == 'payment-result' ||
          uri.path.toLowerCase().contains('payment-result');
    }
    // Exact backend callback path, not a substring of a query value.
    final path = uri.path.toLowerCase();
    return path == '/payments/chapa/callback' ||
        path.endsWith('/payments/chapa/callback');
  }

  Future<void> _configureAndLoad() async {
    // Chapa's hosted checkout uses session state for payment-method selection.
    // Android WebView blocks third-party cookies by default, which makes the
    // Test Bank Payment option appear to do nothing when tapped.
    if (WebViewPlatform.instance is AndroidWebViewPlatform) {
      final androidController = _controller.platform as AndroidWebViewController;
      final cookieManager = WebViewCookieManager().platform;
      await (cookieManager as dynamic).setAcceptThirdPartyCookies(
        androidController,
        true,
      );
    }
    if (!mounted) return;
    await _controller.loadRequest(Uri.parse(widget.checkoutUrl));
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
          onPressed: () {
            if (_completionHandled) return;
            _completionHandled = true;
            Navigator.of(context).pop(false);
          },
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