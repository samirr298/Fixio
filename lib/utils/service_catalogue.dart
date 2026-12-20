import '../model/service_model.dart';
import 'service_id_helper.dart';

class ServiceCatalogue {
  static List<Service> activeCanonicalServices(Iterable<Service> services) {
    final servicesById = <String, Service>{};
    for (final service in services) {
      final serviceId = service.canonicalId;
      if (!service.isActive ||
          !ServiceIdHelper.canonicalTradeIds.contains(serviceId)) {
        continue;
      }

      final existing = servicesById[serviceId];
      if (existing == null || service.id == serviceId) {
        servicesById[serviceId] = service;
      }
    }

    return ServiceIdHelper.canonicalTradeNames.values
        .where(servicesById.containsKey)
        .map((serviceId) => servicesById[serviceId]!)
        .toList(growable: false);
  }
}
