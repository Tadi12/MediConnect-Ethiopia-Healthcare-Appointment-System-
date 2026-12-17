import 'dart:async';
import 'dart:io';

/// Abstraction for monitoring network reachability so [SyncCubit] can
/// automatically flush queued offline actions when connectivity returns.
abstract class NetworkStatusService {
  Stream<bool> get onConnectivityChanged;
  Future<bool> checkReachable();
  void dispose();
}

/// Lightweight reachability monitor using DNS lookup (`InternetAddress.lookup`)
/// with change-only stream emissions. Requires no platform plugin.
class PeriodicNetworkStatusService implements NetworkStatusService {
  PeriodicNetworkStatusService({
    this.interval = const Duration(seconds: 10),
    this.lookupHost = 'example.com',
    this._probe,
  });

  final Duration interval;
  final String lookupHost;
  final Future<bool> Function()? _probe;

  final _controller = StreamController<bool>.broadcast();
  Timer? _timer;
  bool? _lastOnline;
  bool _disposed = false;

  @override
  Stream<bool> get onConnectivityChanged {
    _ensureStarted();
    return _controller.stream;
  }

  void _ensureStarted() {
    if (_disposed || _timer != null) return;
    _timer = Timer.periodic(interval, (_) => checkReachable());
  }

  @override
  Future<bool> checkReachable() async {
    if (_disposed) return false;
    bool online;
    try {
      if (_probe != null) {
        online = await _probe();
      } else {
        final result = await InternetAddress.lookup(
          lookupHost,
        ).timeout(const Duration(seconds: 3));
        online = result.isNotEmpty && result.first.rawAddress.isNotEmpty;
      }
    } catch (_) {
      online = false;
    }
    if (!_disposed && _lastOnline != online) {
      _lastOnline = online;
      _controller.add(online);
    }
    return online;
  }

  @override
  void dispose() {
    _disposed = true;
    _timer?.cancel();
    _timer = null;
    _controller.close();
  }
}
