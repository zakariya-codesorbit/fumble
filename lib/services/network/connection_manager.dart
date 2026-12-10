import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';

class ConnectionManager {
  static final ConnectionManager _instance = ConnectionManager._internal();
  factory ConnectionManager() => _instance;
  ConnectionManager._internal();

  final Connectivity _connectivity = Connectivity();
  bool _isConnected = true;
  final StreamController<bool> _connectionController =
      StreamController<bool>.broadcast();

  Stream<bool> get connectionStream => _connectionController.stream;
  bool get isConnected => _isConnected;

  Future<void> _initialCheck = Future<void>.value();

  /// Completes after the first connectivity check from [initialize].
  Future<void> ready() => _initialCheck;

  void initialize() {
    void applyConnectivity(List<ConnectivityResult> results) {
      _updateConnectionState(_hasNetwork(results));
    }

    _initialCheck = _connectivity.checkConnectivity().then(applyConnectivity);
    _connectivity.onConnectivityChanged.listen(applyConnectivity);
  }

  /// Fresh connectivity read (use before AI / Firebase button actions).
  Future<bool> refresh() async {
    final results = await _connectivity.checkConnectivity();
    final online = _hasNetwork(results);
    _updateConnectionState(online);
    return online;
  }

  static bool _hasNetwork(List<ConnectivityResult> results) {
    return results.isNotEmpty &&
        results.any((result) => result != ConnectivityResult.none);
  }

  void _updateConnectionState(bool hasConnection) {
    if (_isConnected != hasConnection) {
      _isConnected = hasConnection;
      _connectionController.add(_isConnected);
    }
  }

  void dispose() {
    _connectionController.close();
  }
}
