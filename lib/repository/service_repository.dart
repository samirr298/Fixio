import '../model/service_model.dart';

abstract class ServiceRepository {
  Future<List<Service>> getServices();
  Future<Service?> getServiceById(String serviceId);
  Future<List<Service>> getServicesByCategory(String categoryId);
  Future<String> addService(Service service);
}
