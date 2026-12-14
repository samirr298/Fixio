
class Technician {
  final String id;
  final String name;
  final String phone;
  final List<String> serviceIds;
  final double rating;
  final int experienceYears;
  final int completedJobs;
  final bool isVerified;
  final bool isAvailable;
  final double latitude;
  final double longitude;

  Technician({
    required this.id,
    required this.name,
    required this.phone,
    required this.serviceIds,
    required this.rating,
    required this.experienceYears,
    required this.completedJobs,
    required this.isVerified,
    required this.isAvailable,
    required this.latitude,
    required this.longitude,
  });

  Map<String, dynamic> toMap() {
    return {
      'name': name,
      'phone': phone,
      'serviceIds': serviceIds,
      'rating': rating,
      'experienceYears': experienceYears,
      'completedJobs': completedJobs,
      'isVerified': isVerified,
      'isAvailable': isAvailable,
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  factory Technician.fromMap(
      String id,
      Map<String, dynamic> map,
      ) {
    return Technician(
      id: id,
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      serviceIds: List<String>.from(map['serviceIds'] ?? []),
      rating: (map['rating'] ?? 0).toDouble(),
      experienceYears: map['experienceYears'] ?? 0,
      completedJobs: map['completedJobs'] ?? 0,
      isVerified: map['isVerified'] ?? false,
      isAvailable: map['isAvailable'] ?? false,
      latitude: (map['latitude'] ?? 0).toDouble(),
      longitude: (map['longitude'] ?? 0).toDouble(),
    );
  }
}
