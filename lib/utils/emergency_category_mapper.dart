import 'service_id_helper.dart';

class EmergencyCategoryMapper {
  static String? mapCategoryToServiceId(String categoryTitle) {
    final clean = categoryTitle.toLowerCase().trim();

    switch (clean) {
      case 'burst pipe / flooding':
      case 'plumbing & flooding':
      case 'plumbing burst':
        return ServiceIdHelper.fromName('Plumbing');
      case 'electrical spark / blackout':
      case 'electrical & power outage':
      case 'electrical hazard':
        return ServiceIdHelper.fromName('Electrical');
      default:
        return null;
    }
  }
}
