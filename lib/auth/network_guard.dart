import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

class NetworkGuard {
  const NetworkGuard();

  static const _message = 'Check Internet Connection';

  Future<bool> ensureOnline(BuildContext context) async {
    final connectivity = await Connectivity().checkConnectivity();
    final online = connectivity != ConnectivityResult.none;
    if (online) return true;

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text(_message)),
      );
    }
    return false;
  }
}

