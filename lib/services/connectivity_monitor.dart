import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/services.dart';

/// Reports device network reachability and notifies listeners on changes.
abstract class ConnectivityMonitor {
  Future<bool> get isOnline;
  Stream<bool> get onConnectivityChanged;
  void dispose();
}

/// Live connectivity monitor powered by `connectivity_plus`.
class DeviceConnectivityMonitor implements ConnectivityMonitor {
  final Connectivity _connectivity;

  DeviceConnectivityMonitor({Connectivity? connectivity})
      : _connectivity = connectivity ?? Connectivity();

  static bool _hasConnection(List<ConnectivityResult> results) {
    return results.any((result) => result != ConnectivityResult.none);
  }

  @override
  Future<bool> get isOnline async {
    try {
      final results = await _connectivity.checkConnectivity();
      return _hasConnection(results);
    } on MissingPluginException {
      // Allow environments without a connectivity plugin implementation to
      // still attempt network requests directly.
      return true;
    } catch (_) {
      return true;
    }
  }

  @override
  Stream<bool> get onConnectivityChanged {
    return _connectivity.onConnectivityChanged
        .map(_hasConnection)
        .distinct();
  }

  @override
  void dispose() {}
}

/// Deterministic connectivity monitor useful in tests and fallback stubs.
class InMemoryConnectivityMonitor implements ConnectivityMonitor {
  final StreamController<bool> _controller = StreamController<bool>.broadcast();
  bool _online;

  InMemoryConnectivityMonitor({bool initialOnline = true})
      : _online = initialOnline;

  @override
  Future<bool> get isOnline async => _online;

  @override
  Stream<bool> get onConnectivityChanged => _controller.stream;

  void setOnline(bool value) {
    if (_online == value) return;
    _online = value;
    if (!_controller.isClosed) {
      _controller.add(value);
    }
  }

  @override
  void dispose() {
    _controller.close();
  }
}
