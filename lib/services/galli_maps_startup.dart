import 'package:flutter/foundation.dart';

class GalliMapsStartup {
  GalliMapsStartup({
    required this.accessToken,
    required this.initializeSdk,
    void Function(String message)? onWarning,
  }) : _onWarning = onWarning ?? _printWarning;

  final String accessToken;
  final Future<void> Function(String accessToken) initializeSdk;
  final void Function(String message) _onWarning;
  bool _initialized = false;
  bool _configurationWarningShown = false;

  bool get isConfigured => accessToken.trim().isNotEmpty;

  Future<void> initialize() async {
    if (_initialized) return;
    if (!isConfigured) {
      if (!_configurationWarningShown) {
        _onWarning(
          'Galli Maps is not configured. Supply '
          '--dart-define=GALLI_MAPS_ACCESS_TOKEN=<PUBLIC_ACCESS_TOKEN> '
          'to enable map features.',
        );
        _configurationWarningShown = true;
      }
      return;
    }
    await initializeSdk(accessToken.trim());
    _initialized = true;
  }
}

void _printWarning(String message) => debugPrint(message);
