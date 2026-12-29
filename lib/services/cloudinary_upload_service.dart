import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import '../constants/app_config.dart';
import 'fixio_api_client.dart';

class CloudinaryUploadService {
  final http.Client _client;
  final String cloudName;
  final String unsignedPreset;
  final FixioApiClient _apiClient;
  final bool _ownsApiClient;
  final bool requireSignature;

  CloudinaryUploadService({
    http.Client? client,
    FixioApiClient? apiClient,
    String? cloudName,
    String? unsignedPreset,
    bool? requireSignature,
  }) : _client = client ?? http.Client(),
       cloudName = cloudName ?? AppConfig.cloudinaryCloudName,
       unsignedPreset = unsignedPreset ?? AppConfig.cloudinaryUnsignedPreset,
       _apiClient = apiClient ?? FixioApiClient(),
       _ownsApiClient = apiClient == null,
       requireSignature = requireSignature ?? kReleaseMode;

  void close() {
    _client.close();
    if (_ownsApiClient) _apiClient.close();
  }

  static const int maxImageBytes = 8 * 1024 * 1024;
  static const Set<String> _allowedExtensions = {'jpg', 'jpeg', 'png', 'webp'};

  Future<List<String>> uploadImages(
    List<XFile> images, {
    void Function(double progress)? onProgress,
  }) async {
    if (images.length > 5) {
      throw ArgumentError('Choose no more than five photos.');
    }
    if (images.isEmpty) return const [];
    if ((!requireSignature && cloudName.trim().isEmpty) ||
        (!requireSignature && unsignedPreset.trim().isEmpty)) {
      throw StateError(
        'Configure the Cloudinary cloud name and restricted upload preset.',
      );
    }

    final urls = <String>[];
    for (var index = 0; index < images.length; index++) {
      final file = images[index];
      final extension = file.name.split('.').last.toLowerCase();
      if (!_allowedExtensions.contains(extension)) {
        throw FormatException(
          'Unsupported photo format: ${file.name}. Use JPG, PNG, or WebP.',
        );
      }
      final bytes = await file.readAsBytes();
      if (bytes.isEmpty || bytes.length > maxImageBytes) {
        throw FormatException(
          '${file.name} must be a non-empty image no larger than 8 MB.',
        );
      }
      if (!_matchesImageFormat(extension, bytes)) {
        throw FormatException('${file.name} is not a valid supported image.');
      }
      urls.add(
        await _upload(bytes, file.name, index, images.length, onProgress),
      );
    }
    return List.unmodifiable(urls);
  }

  bool _matchesImageFormat(String extension, Uint8List bytes) {
    bool startsWith(List<int> signature) =>
        bytes.length >= signature.length &&
        signature.indexed.every((entry) => bytes[entry.$1] == entry.$2);
    if (extension == 'jpg' || extension == 'jpeg') {
      return startsWith(const [0xff, 0xd8, 0xff]);
    }
    if (extension == 'png') {
      return startsWith(const [0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]);
    }
    return bytes.length >= 12 &&
        bytes[0] == 0x52 &&
        bytes[1] == 0x49 &&
        bytes[2] == 0x46 &&
        bytes[3] == 0x46 &&
        bytes[8] == 0x57 &&
        bytes[9] == 0x45 &&
        bytes[10] == 0x42 &&
        bytes[11] == 0x50;
  }

  Future<String> _upload(
    Uint8List bytes,
    String filename,
    int index,
    int count,
    void Function(double progress)? onProgress,
  ) async {
    final fields = <String, String>{};
    var uploadCloudName = cloudName;
    if (requireSignature) {
      final signature = await _apiClient.post('/api/cloudinary/signature', {});
      final signedCloudName = signature['cloudName'];
      final apiKey = signature['apiKey'];
      final folder = signature['folder'];
      final timestamp = signature['timestamp'];
      final signatureValue = signature['signature'];
      if (signedCloudName is! String ||
          apiKey is! String ||
          folder is! String ||
          timestamp is! int ||
          signatureValue is! String) {
        throw const FormatException('The signed upload response is invalid.');
      }
      uploadCloudName = signedCloudName;
      fields.addAll({
        'api_key': apiKey,
        'folder': folder,
        'timestamp': '$timestamp',
        'signature': signatureValue,
      });
    } else {
      fields['upload_preset'] = unsignedPreset;
    }
    final uri = Uri.https(
      'api.cloudinary.com',
      '/v1_1/$uploadCloudName/image/upload',
    );
    final multipart = http.MultipartRequest('POST', uri)
      ..fields.addAll(fields)
      ..files.add(
        http.MultipartFile.fromBytes('file', bytes, filename: filename),
      );
    final body = multipart.finalize();
    final request = http.StreamedRequest(multipart.method, multipart.url)
      ..headers.addAll(multipart.headers)
      ..contentLength = multipart.contentLength;
    var sent = 0;
    final trackedBody = body.transform(
      StreamTransformer<List<int>, List<int>>.fromHandlers(
        handleData: (chunk, sink) {
          sent += chunk.length;
          final fraction = sent / multipart.contentLength;
          onProgress?.call((index + fraction) / count);
          sink.add(chunk);
        },
      ),
    );
    final responseFuture = _client.send(request);
    await request.sink.addStream(trackedBody);
    await request.sink.close();
    final response = await responseFuture;
    final responseText = await response.stream.bytesToString();
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final cloudinaryMessage = _readCloudinaryError(responseText);
      final details = cloudinaryMessage == null
          ? ''
          : ': $cloudinaryMessage';
      throw StateError(
        'Cloudinary upload failed (${response.statusCode})$details.',
      );
    }
    final data = jsonDecode(responseText);
    final secureUrl = data is Map ? data['secure_url'] : null;
    final parsed = secureUrl is String ? Uri.tryParse(secureUrl) : null;
    if (parsed == null ||
        parsed.scheme != 'https' ||
        parsed.host != 'res.cloudinary.com') {
      throw const FormatException('Cloudinary returned an invalid secure URL.');
    }
    return parsed.toString();
  }

  String? _readCloudinaryError(String responseText) {
    try {
      final response = jsonDecode(responseText);
      final error = response is Map ? response['error'] : null;
      final message = error is Map ? error['message'] : null;
      return message is String && message.trim().isNotEmpty
          ? message.trim()
          : null;
    } on FormatException {
      return null;
    }
  }
}
