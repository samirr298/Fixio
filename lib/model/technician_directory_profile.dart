class TechnicianDirectoryProfile {
  const TechnicianDirectoryProfile({
    required this.technicianId,
    required this.name,
    required this.serviceIds,
    required this.workType,
    required this.verificationStatus,
    required this.isAvailable,
    required this.rating,
    required this.reviewCount,
    required this.experienceYears,
    required this.completedJobs,
    required this.distanceKm,
    this.latitude,
    this.longitude,
  });

  final String technicianId;
  final String name;
  final List<String> serviceIds;
  final String? workType;
  final String? verificationStatus;
  final bool? isAvailable;
  final double? rating;
  final int? reviewCount;
  final int? experienceYears;
  final int? completedJobs;
  final double? distanceKm;
  final double? latitude;
  final double? longitude;

  bool get isVerified => verificationStatus == 'approved';

  String get ratingSummary {
    final value = rating;
    if (value == null || !value.isFinite) return 'Rating unavailable';
    if (value <= 0) {
      return reviewCount == 0 ? 'No ratings yet' : 'Rating unavailable';
    }
    return reviewCount == null
        ? value.toStringAsFixed(1)
        : '${value.toStringAsFixed(1)} ($reviewCount reviews)';
  }

  String get experienceSummary => experienceYears == null
      ? 'Experience unavailable'
      : '$experienceYears years experience';

  String get completedJobsSummary => completedJobs == null
      ? 'Completed job count unavailable'
      : '$completedJobs completed jobs';

  String get availabilitySummary => isAvailable == null
      ? 'Availability not provided'
      : isAvailable!
      ? 'Available'
      : 'Unavailable';

  String get verificationSummary {
    final status = verificationStatus;
    if (status == null) return 'Verification status unavailable';
    return status == 'approved'
        ? 'Verified'
        : status == 'pending'
        ? 'Verification pending'
        : 'Not verified';
  }

  factory TechnicianDirectoryProfile.fromMap(Map<String, dynamic> map) {
    final serviceIds = map['serviceIds'];
    final rating = map['rating'];
    final distance = map['distanceKm'];
    final latitude = map['latitude'];
    final longitude = map['longitude'];
    return TechnicianDirectoryProfile(
      technicianId: map['technicianId'] is String
          ? map['technicianId'] as String
          : '',
      name: map['name'] is String ? map['name'] as String : '',
      serviceIds: serviceIds is List
          ? serviceIds.whereType<String>().toList(growable: false)
          : const [],
      workType: map['workType'] is String ? map['workType'] as String : null,
      verificationStatus: map['verificationStatus'] is String
          ? map['verificationStatus'] as String
          : null,
      isAvailable: map['isAvailable'] is bool
          ? map['isAvailable'] as bool
          : null,
      rating: rating is num ? rating.toDouble() : null,
      reviewCount: map['reviewCount'] is int ? map['reviewCount'] as int : null,
      experienceYears: map['experienceYears'] is int
          ? map['experienceYears'] as int
          : null,
      completedJobs: map['completedJobs'] is int
          ? map['completedJobs'] as int
          : null,
      distanceKm: distance is num ? distance.toDouble() : null,
      latitude: latitude is num ? latitude.toDouble() : null,
      longitude: longitude is num ? longitude.toDouble() : null,
    );
  }
}

class TechnicianDirectoryPage {
  const TechnicianDirectoryPage({
    required this.technicians,
    required this.nextCursor,
    required this.hasMore,
  });

  final List<TechnicianDirectoryProfile> technicians;
  final String? nextCursor;
  final bool hasMore;

  factory TechnicianDirectoryPage.fromMap(Map<String, dynamic> map) {
    final technicians = map['technicians'];
    final cursor = map['nextCursor'];
    final hasMore = map['hasMore'];
    if (technicians is! List ||
        (cursor != null && cursor is! String) ||
        hasMore is! bool ||
        hasMore != (cursor != null)) {
      throw StateError('The technician discovery response is invalid.');
    }

    return TechnicianDirectoryPage(
      technicians: technicians
          .map((value) {
            if (value is! Map) {
              throw StateError('A technician discovery entry is invalid.');
            }
            return TechnicianDirectoryProfile.fromMap(
              Map<String, dynamic>.from(value),
            );
          })
          .toList(growable: false),
      nextCursor: cursor as String?,
      hasMore: hasMore,
    );
  }
}

class AssignedTechnicianProfile {
  const AssignedTechnicianProfile({
    required this.technicianId,
    required this.name,
    required this.workType,
    required this.verificationStatus,
    required this.rating,
    required this.phone,
    this.serviceIds = const [],
    this.isAvailable,
    this.reviewCount,
    this.experienceYears,
    this.completedJobs,
  });

  final String technicianId;
  final String name;
  final String? workType;
  final String? verificationStatus;
  final double? rating;
  final String? phone;
  final List<String> serviceIds;
  final bool? isAvailable;
  final int? reviewCount;
  final int? experienceYears;
  final int? completedJobs;

  bool get isVerified => verificationStatus == 'approved';

  factory AssignedTechnicianProfile.fromMap(Map<String, dynamic> map) {
    final rating = map['rating'];
    return AssignedTechnicianProfile(
      technicianId: map['technicianId'] is String
          ? map['technicianId'] as String
          : '',
      name: map['name'] is String ? map['name'] as String : '',
      workType: map['workType'] is String ? map['workType'] as String : null,
      verificationStatus: map['verificationStatus'] is String
          ? map['verificationStatus'] as String
          : null,
      rating: rating is num ? rating.toDouble() : null,
      phone: map['phone'] is String ? map['phone'] as String : null,
      serviceIds: map['serviceIds'] is List
          ? (map['serviceIds'] as List).whereType<String>().toList(
              growable: false,
            )
          : const [],
      isAvailable: map['isAvailable'] is bool
          ? map['isAvailable'] as bool
          : null,
      reviewCount: map['reviewCount'] is int ? map['reviewCount'] as int : null,
      experienceYears: map['experienceYears'] is int
          ? map['experienceYears'] as int
          : null,
      completedJobs: map['completedJobs'] is int
          ? map['completedJobs'] as int
          : null,
    );
  }
}
