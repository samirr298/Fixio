class AppConfig {
  static const galliMapsAccessToken = String.fromEnvironment(
    'GALLI_MAPS_ACCESS_TOKEN',
  );
  static const galliMapsLightStyleUri =
      'https://gtiles.gallimap.com/styles/light/style.json?format=json';
  static final fixioApiBaseUri = Uri.parse(
    const String.fromEnvironment(
      'FIXIO_API_BASE_URL',
      defaultValue: 'https://fixio-api-dev.onrender.com/',
    ),
  );
}
