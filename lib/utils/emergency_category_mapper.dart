class EmergencyCategoryMapper {
  static String? mapCategoryToServiceId(String categoryTitle) {
    final clean = categoryTitle
        .toLowerCase()
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll('&', ' and ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();

    const canonicalAliases = {
      'plumbing': 'plumbing',
      'heating ac': 'heating_ac',
      'heating and ac': 'heating_ac',
      'ac repair': 'heating_ac',
      'air conditioning': 'heating_ac',
      'electrical': 'electrical',
      'appliances': 'appliances',
      'carpentry': 'carpentry',
      'painting': 'painting',
    };
    if (canonicalAliases.containsKey(clean)) {
      return canonicalAliases[clean];
    }

    switch (clean) {
      case 'burst pipe / flooding':
      case 'plumbing and flooding':
      case 'plumbing burst':
      case 'pipe repair':
      case 'drain cleaning':
        return 'plumbing';
      case 'electrical spark / blackout':
      case 'electrical and power outage':
      case 'electrical hazard':
      case 'electrical repair':
        return 'electrical';
      case 'ac repair':
        return 'heating_ac';
      default:
        return null;
    }
  }
}
