import 'package:cloud_firestore/cloud_firestore.dart';

import '../model/service_model.dart';
import '../utils/service_id_helper.dart';

class ServiceFirestoreService {
  final FirebaseFirestore _firestore;

  ServiceFirestoreService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  Future<List<Service>> getServices() async {
    final snapshot = await _firestore.collection('services').get();
    return snapshot.docs.map((doc) {
      return Service.fromMap(doc.id, doc.data());
    }).toList();
  }

  Future<Service?> getServiceById(String serviceId) async {
    final canonicalId = ServiceIdHelper.fromName(serviceId);
    if (!ServiceIdHelper.isValidServiceId(canonicalId)) {
      throw ArgumentError.value(serviceId, 'serviceId', 'Invalid service ID');
    }

    final document = await _firestore
        .collection('services')
        .doc(canonicalId)
        .get();
    if (!document.exists || document.data() == null) {
      return null;
    }
    return Service.fromMap(document.id, document.data()!);
  }

  Future<List<Service>> getServicesByCategory(String categoryId) async {
    final snapshot = await _firestore
        .collection('services')
        .where('categoryId', isEqualTo: categoryId)
        .where('isActive', isEqualTo: true)
        .get();
    return snapshot.docs.map((doc) {
      return Service.fromMap(doc.id, doc.data());
    }).toList();
  }

  Future<String> addService(Service service) async {
    final canonicalId = service.canonicalId;
    if (!ServiceIdHelper.isValidServiceId(canonicalId)) {
      throw ArgumentError.value(
        service.title,
        'service.title',
        'Cannot create a service without a valid canonical ID',
      );
    }

    final services = _firestore.collection('services');
    final existingServices = await services.get();
    for (final document in existingServices.docs) {
      if (document.id == canonicalId) {
        continue;
      }

      final existingTitle = document.data()['title'];
      if (existingTitle is String &&
          ServiceIdHelper.fromName(existingTitle) == canonicalId) {
        throw StateError(
          'A service with canonical ID "$canonicalId" already exists as '
          'document "${document.id}". Migrate that record before creating '
          'the canonical document.',
        );
      }
    }

    final documentReference = services.doc(canonicalId);
    return _firestore.runTransaction<String>((transaction) async {
      final existingDocument = await transaction.get(documentReference);
      if (existingDocument.exists) {
        final existingData = existingDocument.data();
        final existingService = existingData == null
            ? null
            : Service.fromMap(existingDocument.id, existingData);
        if (existingService?.canonicalId != canonicalId) {
          throw StateError(
            'Service document "$canonicalId" exists with a different '
            'canonical title; refusing to overwrite it.',
          );
        }
        return canonicalId;
      }

      transaction.set(documentReference, service.toMap());
      return canonicalId;
    });
  }
}
