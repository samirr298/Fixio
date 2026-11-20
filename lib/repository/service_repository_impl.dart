import '../model/service_model.dart';
import '../services/service_firestore_service.dart';
import 'service_repository.dart';

class ServiceRepositoryImpl implements ServiceRepository {
  final ServiceFirestoreService _firestoreService;

  ServiceRepositoryImpl(this._firestoreService);
  @override
  Future<List<Service>> getServices() {
    return _firestoreService.getServices();
  }

  @override
  Future<Service?> getServiceById(String serviceId) {
    return _firestoreService.getServiceById(serviceId);
  }

  @override
  Future<List<Service>> getServicesByCategory(String categoryId) {
    return _firestoreService.getServicesByCategory(categoryId);
  }

  @override
  Future<String> addService(Service service) {
    return _firestoreService.addService(service);
  }
}
