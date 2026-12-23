import 'package:flutter_test/flutter_test.dart';
import 'package:fixio/services/galli_maps_startup.dart';

void main() {
  test('initializes the SDK once with the configured access token', () async {
    var initializeCount = 0;
    String? initializedToken;
    final startup = GalliMapsStartup(
      accessToken: '  public-test-token  ',
      initializeSdk: (token) async {
        initializeCount++;
        initializedToken = token;
      },
    );

    await startup.initialize();
    await startup.initialize();

    expect(initializeCount, 1);
    expect(initializedToken, 'public-test-token');
  });

  test('does not initialize the SDK when the token is missing', () async {
    var initializeCount = 0;
    final warnings = <String>[];
    final startup = GalliMapsStartup(
      accessToken: ' ',
      initializeSdk: (_) async => initializeCount++,
      onWarning: warnings.add,
    );

    await startup.initialize();
    await startup.initialize();

    expect(startup.isConfigured, isFalse);
    expect(initializeCount, 0);
    expect(warnings, hasLength(1));
    expect(warnings.single, contains('GALLI_MAPS_ACCESS_TOKEN'));
  });
}
