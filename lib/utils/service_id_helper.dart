class ServiceIdHelper {
  static const Map<String, String> canonicalTradeNames = {
    'Plumbing': 'plumbing',
    'Electrical': 'electrical',
    'Heating & AC': 'heating_ac',
    'Appliances': 'appliances',
    'Carpentry': 'carpentry',
    'Painting': 'painting',
  };
  static final Set<String> canonicalTradeIds = canonicalTradeNames.values
      .toSet();

  static const Map<String, String> _skillAliases = {
    'plumbing_drainage': 'plumbing',
    'plumbing_repair': 'plumbing',
    'pipe_leak_expert': 'plumbing',
    'pipe_leak_diagnostic_rapid_sealing': 'plumbing',
    'drainage_unclogging_jetting': 'plumbing',
    'drain_cleaning': 'plumbing',
    'bathroom_fixture_installation': 'plumbing',
    'water_heater': 'plumbing',
    'water_heater_geyser_diagnostic': 'plumbing',
    'pex_pvc_pipe_welding': 'plumbing',
    'emergency_pipe_leak_repair': 'plumbing',
    'full_bathroom_plumbing_inspection': 'plumbing',
    'clogged_sink_trap_cleaning': 'plumbing',
    'electrical_repair': 'electrical',
    'electrical_wiring': 'electrical',
    'circuit_breaker': 'electrical',
    'carpentry_roofing': 'carpentry',
    'carpentry_repair': 'carpentry',
    'hvac_maintenance': 'heating_ac',
    'appliance_installation': 'appliances',
  };

  static final RegExp _separatorPattern = RegExp(r'[^a-z0-9]+');
  static final RegExp _edgeSeparatorPattern = RegExp(r'^_+|_+$');
  static final RegExp _canonicalIdPattern = RegExp(
    r'^[a-z][a-z0-9]*(?:_[a-z0-9]+)*$',
  );

  static String fromName(String serviceName) {
    final normalized = serviceName
        .trim()
        .toLowerCase()
        .replaceAll(_separatorPattern, '_')
        .replaceAll(_edgeSeparatorPattern, '');

    return _skillAliases[normalized] ?? normalized;
  }

  static bool isValidServiceId(String serviceId) {
    return _canonicalIdPattern.hasMatch(serviceId);
  }

  static List<String> canonicalizeTradeIds(Iterable<String> serviceIds) {
    final canonicalIds = <String>[];
    for (final serviceId in serviceIds) {
      final canonicalId = fromName(serviceId);
      if (canonicalTradeIds.contains(canonicalId) &&
          !canonicalIds.contains(canonicalId)) {
        canonicalIds.add(canonicalId);
      }
    }
    return canonicalIds;
  }

  static String fromSkillLabel(
    String skillLabel, {
    required String serviceCategory,
  }) {
    final skillId = fromName(skillLabel);
    if (canonicalTradeIds.contains(skillId)) {
      return skillId;
    }

    final categoryId = fromName(serviceCategory);
    return canonicalTradeIds.contains(categoryId) ? categoryId : '';
  }
}
