class ServiceCategory {
  final String id;
  final String title;
  final String icon;
  final List<String> subServices;
  final bool isPopular;

  ServiceCategory({
    required this.id,
    required this.title,
    required this.icon,
    required this.subServices,
    required this.isPopular,
  });

  static String normalizeTitle(String title) {
    return title.trim().replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
  }

  static List<ServiceCategory> deduplicateByTitle(
    Iterable<ServiceCategory> categories,
  ) {
    final uniqueCategories = <String, ServiceCategory>{};

    for (final category in categories) {
      final normalizedTitle = normalizeTitle(category.title);
      final key = normalizedTitle.isEmpty
          ? 'empty:${category.id}'
          : normalizedTitle;
      final existing = uniqueCategories[key];
      if (existing == null) {
        uniqueCategories[key] = category;
        continue;
      }

      final mergedSubServices = <String>[];
      final seenSubServices = <String>{};
      for (final subService in [
        ...existing.subServices,
        ...category.subServices,
      ]) {
        final cleanSubService = subService.trim();
        final normalizedSubService = normalizeTitle(cleanSubService);
        if (cleanSubService.isNotEmpty &&
            seenSubServices.add(normalizedSubService)) {
          mergedSubServices.add(cleanSubService);
        }
      }

      uniqueCategories[key] = ServiceCategory(
        id: existing.id,
        title: existing.title.trim().isNotEmpty
            ? existing.title.trim()
            : category.title.trim(),
        icon: existing.icon.trim().isNotEmpty ? existing.icon : category.icon,
        subServices: mergedSubServices,
        isPopular: existing.isPopular || category.isPopular,
      );
    }

    return uniqueCategories.values.toList(growable: false);
  }

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'icon': icon,
      'subServices': subServices,
      'isPopular': isPopular,
    };
  }

  factory ServiceCategory.fromMap(String id, Map<String, dynamic> map) {
    return ServiceCategory(
      id: id,
      title: map['title'] ?? '',
      icon: map['icon'] ?? '',
      subServices: List<String>.from(map['subServices'] ?? []),
      isPopular: map['isPopular'] ?? false,
    );
  }
}
