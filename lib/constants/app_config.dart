class AppConfig {
  static const galliMapsAccessToken = String.fromEnvironment(
    'GALLI_MAPS_ACCESS_TOKEN',
  );
  static const cloudinaryCloudName = String.fromEnvironment(
    'CLOUDINARY_CLOUD_NAME',
    defaultValue: 'mry1znzs',
  );
  static const cloudinaryUnsignedPreset = String.fromEnvironment(
    'CLOUDINARY_UNSIGNED_PRESET',
    defaultValue: 'fixio_booking_uploads',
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
