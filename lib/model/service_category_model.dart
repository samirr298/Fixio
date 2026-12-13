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
  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'icon': icon,
      'subServices': subServices,
      'isPopular': isPopular,
    };
  }
  factory ServiceCategory.fromMap(
      String id,
      Map<String, dynamic> map,
      ) {
    return ServiceCategory(
      id: id,
      title: map['title'] ?? '',
      icon: map['icon'] ?? '',
      subServices: List<String>.from(map['subServices'] ?? []),
      isPopular: map['isPopular'] ?? false,
    );
  }
}
