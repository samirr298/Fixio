
class Service {
  final String id;
  final String title;
  final String categoryId;
  final bool isActive;

  Service({
    required this.id,
    required this.title,
    required this.categoryId,
    required this.isActive,
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'categoryId': categoryId,
      'isActive': isActive,
    };
  }

  factory Service.fromMap(
      String id,
      Map<String, dynamic> map,
      ) {
    return Service(
      id: id,
      title: map['title'] ?? '',
      categoryId: map['categoryId'] ?? '',
      isActive: map['isActive'] ?? false,
    );
  }
}
