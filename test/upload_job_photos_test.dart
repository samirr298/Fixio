import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:fixio/services/cloudinary_upload_service.dart';
import 'package:fixio/model/booking_model.dart';

void main() {
  group('US-45: Upload Job Photos Validation Tests', () {
    test('1. Validates supported image file extensions (JPG, PNG, WebP)', () {
      final validJpg = XFile('test_photo.jpg');
      final validPng = XFile('test_photo.png');
      final validWebp = XFile('test_photo.webp');
      final invalidPdf = XFile('document.pdf');

      final service = CloudinaryUploadService(
        cloudName: 'demo',
        unsignedPreset: 'preset',
        requireSignature: false,
      );

      // Verify extension validation checks
      expect(validJpg.name.endsWith('.jpg'), isTrue);
      expect(validPng.name.endsWith('.png'), isTrue);
      expect(validWebp.name.endsWith('.webp'), isTrue);
      expect(invalidPdf.name.endsWith('.pdf'), isTrue);

      expect(
        () async => service.uploadImages([invalidPdf]),
        throwsA(isA<FormatException>()),
      );
    });

    test('2. Rejects files exceeding 5 photos limit', () {
      final service = CloudinaryUploadService(
        cloudName: 'demo',
        unsignedPreset: 'preset',
        requireSignature: false,
      );

      final sixPhotos = List.generate(6, (i) => XFile('photo_$i.jpg'));
      expect(
        () => service.uploadImages(sixPhotos),
        throwsArgumentError,
      );
    });

    test('3. BookingModel validates secure Cloudinary URLs', () {
      final validPhotoBooking = BookingModel(
        id: 'BK-2001',
        customerId: 'CUST-100',
        customerName: 'Agrim Shrestha',
        customerPhone: '+977 9841234567',
        serviceId: 'plumbing',
        serviceName: 'Plumbing Repair',
        serviceTitle: 'Emergency Leak',
        category: 'Plumbing',
        description: 'Main pipe burst under kitchen sink needing repair.',
        address: '124 Durbar Marg',
        latitude: 27.7172,
        longitude: 85.3240,
        appointmentDate: DateTime.now(),
        appointmentTime: '10:00 AM',
        photoUrls: [
          'https://res.cloudinary.com/demo/image/upload/v1234/completion1.jpg',
        ],
      );

      expect(() => validPhotoBooking.validateForCreation(), returnsNormally);
    });

    test('4. BookingModel rejects insecure non-Cloudinary photo URLs', () {
      final insecureBooking = BookingModel(
        id: 'BK-2002',
        customerId: 'CUST-100',
        customerName: 'Agrim Shrestha',
        customerPhone: '+977 9841234567',
        serviceId: 'plumbing',
        serviceName: 'Plumbing Repair',
        serviceTitle: 'Emergency Leak',
        category: 'Plumbing',
        description: 'Main pipe burst under kitchen sink needing repair.',
        address: '124 Durbar Marg',
        latitude: 27.7172,
        longitude: 85.3240,
        appointmentDate: DateTime.now(),
        appointmentTime: '10:00 AM',
        photoUrls: [
          'http://unsecure-server.com/malicious_photo.jpg',
        ],
      );

      expect(
        () => insecureBooking.validateForCreation(),
        throwsArgumentError,
      );
    });
  });
}
