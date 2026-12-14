class Technician {
  final String id;
  final String name;
  final String phone;

  // Services the technician provides
  final List<String> serviceIds;

  // Professional onboarding info
  final String workType;
  final String location;

  // Ratings and experience
  final double rating;
  final int reviewCount;
  final int experienceYears;
  final int completedJobs;

  // Verification and availability
  final String verificationStatus;
  final bool isAvailable;

  // Location and coverage
  final double latitude;
  final double longitude;
  final double serviceRadiusKm;

  // Timestamps
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Technician({
    required this.id,
    required this.name,
    required this.phone,
    required this.serviceIds,
    this.workType = 'Independent Contractor',
    this.location = 'Kathmandu Valley',
    this.rating = 0.0,
    this.reviewCount = 0,
    required this.experienceYears,
    this.completedJobs = 0,
    this.verificationStatus = 'pending',
    this.isAvailable = false,
    this.latitude = 27.7172,
    this.longitude = 85.3240,
    this.serviceRadiusKm = 10.0,
    this.createdAt,
    this.updatedAt,
  });

  bool get isVerified => verificationStatus == 'approved';

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'uid': id,
      'name': name,
      'phone': phone,
      'serviceIds': serviceIds,
      'workType': workType,
      'location': location,
      'rating': rating,
      'reviewCount': reviewCount,
      'experienceYears': experienceYears,
      'completedJobs': completedJobs,
      'verificationStatus': verificationStatus,
      'isAvailable': isAvailable,
      'latitude': latitude,
      'longitude': longitude,
      'serviceRadiusKm': serviceRadiusKm,
    };
    if (createdAt != null) map['createdAt'] = createdAt;
    if (updatedAt != null) map['updatedAt'] = updatedAt;
    return map;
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
      workType: map['workType'] ?? 'Independent Contractor',
      location: map['location'] ?? 'Kathmandu Valley',
      rating: (map['rating'] ?? 0).toDouble(),
      reviewCount: map['reviewCount'] ?? 0,
      experienceYears: map['experienceYears'] ?? 0,
      completedJobs: map['completedJobs'] ?? 0,
      verificationStatus: map['verificationStatus'] ?? 'pending',
      isAvailable: map['isAvailable'] ?? false,
      latitude: (map['latitude'] ?? 27.7172).toDouble(),
      longitude: (map['longitude'] ?? 85.3240).toDouble(),
      serviceRadiusKm: (map['serviceRadiusKm'] ?? 10.0).toDouble(),
      createdAt: (map['createdAt'] as dynamic)?.toDate(),
      updatedAt: (map['updatedAt'] as dynamic)?.toDate(),
    );
  }
}
