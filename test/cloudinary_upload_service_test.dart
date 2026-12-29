import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';

import 'package:fixio/services/cloudinary_upload_service.dart';

class _Cloudinary400Client extends http.BaseClient {
  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    await request.finalize().drain<void>();
    return http.StreamedResponse(
      Stream.value(
        utf8.encode(
          '{"error":{"message":"Upload preset must allow unsigned uploads"}}',
        ),
      ),
      400,
      request: request,
    );
  }
}

void main() {
  test('shows Cloudinary response detail for upload errors', () async {
    final service = CloudinaryUploadService(
      client: _Cloudinary400Client(),
      cloudName: 'mry1znzs',
      unsignedPreset: 'fixio_booking_uploads',
      requireSignature: false,
    );
    final photo = XFile.fromData(
      Uint8List.fromList([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
      path: 'problem.png',
    );

    try {
      await expectLater(
        service.uploadImages([photo]),
        throwsA(
          isA<StateError>().having(
            (error) => error.message.toString(),
            'message',
            contains('Upload preset must allow unsigned uploads'),
          ),
        ),
      );
    } finally {
      service.close();
    }
  });
}
