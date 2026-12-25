import '../utils/service_id_helper.dart';

class Technician {
  final String id;
  final String name;
  final String phone;

  // Services the technician provides
  final List<String> serviceIds;

  // Professional onboarding info
  final String workType;
  final String location;
  final bool hasLocationData;

  // Ratings and experience
  final double rating;
  final int reviewCount;
  final int experienceYears;
  final int completedJobs;
  final bool hasRatingData;
  final bool hasReviewCountData;
  final bool hasExperienceData;
  final bool hasCompletedJobsData;

  // Verification and availability
  final String verificationStatus;
  final bool isAvailable;
  final bool hasVerificationStatusData;
  final bool hasAvailabilityData;
  final String? activeEmergencyRequestId;

  // Working Hours (US-31)
  final Map<String, dynamic> workingHours;

  // Service Pricing (US-41)
  final double hourlyRate;
  final double calloutFee;
  final Map<String, double> serviceRates;

  // Location and coverage (0.0 if missing/invalid to prevent silent fake Kathmandu coordinates)
  final double latitude;
  final double longitude;
  final double serviceRadiusKm;
  final bool _hasConfiguredCoordinates;
  final bool _hasConfiguredServiceRadius;

  // Timestamps
  final DateTime? createdAt;
  final DateTime? updatedAt;

  Technician({
    required this.id,
    required this.name,
    required this.phone,
    required this.serviceIds,
    this.workType = 'Independent Contractor',
    this.location = '',
    this.rating = 0.0,
    this.reviewCount = 0,
    required this.experienceYears,
    this.completedJobs = 0,
    this.verificationStatus = 'pending',
    this.isAvailable = false,
    bool? hasLocationData,
    this.hasRatingData = true,
    this.hasReviewCountData = true,
    this.hasExperienceData = true,
    this.hasCompletedJobsData = false,
    this.hasVerificationStatusData = true,
    this.hasAvailabilityData = true,
    this.activeEmergencyRequestId,
    Map<String, dynamic>? workingHours,
    this.hourlyRate = 0.0,
    this.calloutFee = 0.0,
    Map<String, double>? serviceRates,
    double? latitude,
    double? longitude,
    double? serviceRadiusKm,
    this.createdAt,
    this.updatedAt,
  }) : serviceRates = serviceRates ?? const {},
       latitude = latitude ?? 0.0,
       hasLocationData = hasLocationData ?? location.trim().isNotEmpty,
       longitude = longitude ?? 0.0,
       serviceRadiusKm = serviceRadiusKm ?? 0.0,
       _hasConfiguredCoordinates = latitude != null && longitude != null,
       _hasConfiguredServiceRadius = serviceRadiusKm != null,
       workingHours = workingHours ?? defaultWorkingHours();

  bool get isVerified => verificationStatus == 'approved';

  String get ratingSummary {
    if (!hasRatingData || !rating.isFinite) return 'Rating unavailable';
    if (rating <= 0) {
      return hasReviewCountData && reviewCount == 0
          ? 'No ratings yet'
          : 'Rating unavailable';
    }
    return hasReviewCountData
        ? '${rating.toStringAsFixed(1)} ($reviewCount reviews)'
        : rating.toStringAsFixed(1);
  }

  String get experienceSummary => hasExperienceData
      ? '$experienceYears years experience'
      : 'Experience unavailable';

  String get completedJobsSummary => hasCompletedJobsData
      ? '$completedJobs completed jobs'
      : 'Completed job count unavailable';

  String get availabilitySummary {
    if (!hasAvailabilityData) return 'Availability not provided';
    return isAvailable ? 'Available' : 'Unavailable';
  }

  String get verificationSummary {
    if (!hasVerificationStatusData) return 'Verification status unavailable';
    return isVerified
        ? 'Verified'
        : verificationStatus == 'pending'
        ? 'Verification pending'
        : 'Not verified';
  }

  void validateForRegistration() {
    if (id.trim().isEmpty) {
      throw ArgumentError('An authenticated technician ID is required.');
    }
    if (name.trim().isEmpty) {
      throw ArgumentError('A technician name is required.');
    }
    if (phone.trim().isEmpty) {
      throw ArgumentError('A technician phone number is required.');
    }
    if (serviceIds.isEmpty ||
        serviceIds.any(
          (serviceId) => !ServiceIdHelper.isValidServiceId(serviceId),
        )) {
      throw ArgumentError('At least one valid technician service is required.');
    }
    if (workType.trim().isEmpty || location.trim().isEmpty) {
      throw ArgumentError('Work arrangement and location are required.');
    }
    if (experienceYears < 0) {
      throw ArgumentError('Experience years cannot be negative.');
    }
  }

  // Validates whether a GPS location was configured and is within valid bounds.
  bool get hasValidCoordinates =>
      _hasConfiguredCoordinates &&
      latitude.isFinite &&
      longitude.isFinite &&
      latitude >= -90 &&
      latitude <= 90 &&
      longitude >= -180 &&
      longitude <= 180;

  bool get hasValidServiceRadius =>
      _hasConfiguredServiceRadius &&
      serviceRadiusKm.isFinite &&
      serviceRadiusKm > 0.0;

  Technician copyWithServiceIds(List<String> updatedServiceIds) {
    return Technician(
      id: id,
      name: name,
      phone: phone,
      serviceIds: updatedServiceIds,
      workType: workType,
      location: location,
      rating: rating,
      reviewCount: reviewCount,
      experienceYears: experienceYears,
      completedJobs: completedJobs,
      verificationStatus: verificationStatus,
      isAvailable: isAvailable,
      hasLocationData: hasLocationData,
      hasRatingData: hasRatingData,
      hasReviewCountData: hasReviewCountData,
      hasExperienceData: hasExperienceData,
      hasCompletedJobsData: hasCompletedJobsData,
      hasVerificationStatusData: hasVerificationStatusData,
      hasAvailabilityData: hasAvailabilityData,
      activeEmergencyRequestId: activeEmergencyRequestId,
      workingHours: workingHours,
      hourlyRate: hourlyRate,
      calloutFee: calloutFee,
      serviceRates: serviceRates,
      latitude: _hasConfiguredCoordinates ? latitude : null,
      longitude: _hasConfiguredCoordinates ? longitude : null,
      serviceRadiusKm: _hasConfiguredServiceRadius ? serviceRadiusKm : null,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  Technician copyWithServicePricing({
    required double newHourlyRate,
    required double newCalloutFee,
    required Map<String, double> newServiceRates,
  }) {
    return Technician(
      id: id,
      name: name,
      phone: phone,
      serviceIds: serviceIds,
      workType: workType,
      location: location,
      rating: rating,
      reviewCount: reviewCount,
      experienceYears: experienceYears,
      completedJobs: completedJobs,
      verificationStatus: verificationStatus,
      isAvailable: isAvailable,
      hasLocationData: hasLocationData,
      hasRatingData: hasRatingData,
      hasReviewCountData: hasReviewCountData,
      hasExperienceData: hasExperienceData,
      hasCompletedJobsData: hasCompletedJobsData,
      hasVerificationStatusData: hasVerificationStatusData,
      hasAvailabilityData: hasAvailabilityData,
      activeEmergencyRequestId: activeEmergencyRequestId,
      workingHours: workingHours,
      hourlyRate: newHourlyRate,
      calloutFee: newCalloutFee,
      serviceRates: newServiceRates,
      latitude: _hasConfiguredCoordinates ? latitude : null,
      longitude: _hasConfiguredCoordinates ? longitude : null,
      serviceRadiusKm: _hasConfiguredServiceRadius ? serviceRadiusKm : null,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }

  static Map<String, dynamic> defaultWorkingHours() {
    const days = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday',
    ];
    final Map<String, dynamic> schedule = {};
    for (var day in days) {
      final isWeekend = day == 'saturday' || day == 'sunday';
      schedule[day] = {'enabled': !isWeekend, 'start': '09:00', 'end': '17:00'};
    }
    return schedule;
  }

  Map<String, dynamic> toMap() {
    final map = <String, dynamic>{
      'uid': id,
      'name': name,
      'phone': phone,
      'serviceIds': serviceIds,
      'workingHours': workingHours,
      'hourlyRate': hourlyRate,
      'calloutFee': calloutFee,
      'serviceRates': serviceRates,
    };
    if (workType.trim().isNotEmpty) map['workType'] = workType;
    if (hasLocationData && location.trim().isNotEmpty) {
      map['location'] = location;
    }
    if (hasRatingData) map['rating'] = rating;
    if (hasReviewCountData) map['reviewCount'] = reviewCount;
    if (hasExperienceData) map['experienceYears'] = experienceYears;
    if (hasCompletedJobsData) map['completedJobs'] = completedJobs;
    if (hasVerificationStatusData) {
      map['verificationStatus'] = verificationStatus;
    }
    if (hasAvailabilityData) map['isAvailable'] = isAvailable;
    if (_hasConfiguredCoordinates) {
      map['latitude'] = latitude;
      map['longitude'] = longitude;
    }
    if (_hasConfiguredServiceRadius) {
      map['serviceRadiusKm'] = serviceRadiusKm;
    }
    if (createdAt != null) map['createdAt'] = createdAt;
    if (updatedAt != null) map['updatedAt'] = updatedAt;
    return map;
  }

  factory Technician.fromMap(String id, Map<String, dynamic> map) {
    final latitude = map['latitude'];
    final longitude = map['longitude'];
    final serviceRadiusKm = map['serviceRadiusKm'];
    final rating = map['rating'];
    final reviewCount = map['reviewCount'];
    final experienceYears = map['experienceYears'];
    final completedJobs = map['completedJobs'];
    final verificationStatus = map['verificationStatus'];
    final isAvailable = map['isAvailable'];
    final location = map['location'];
    final hourlyRate = map['hourlyRate'];
    final calloutFee = map['calloutFee'];
    final rawServiceRates = map['serviceRates'];

    Map<String, double> parsedServiceRates = {};
    if (rawServiceRates is Map) {
      rawServiceRates.forEach((key, value) {
        if (key is String && value is num) {
          parsedServiceRates[key] = value.toDouble();
        }
      });
    }

    return Technician(
      id: id,
      name: map['name'] ?? '',
      phone: map['phone'] ?? '',
      serviceIds: List<String>.from(map['serviceIds'] ?? []),
      workType: map['workType'] is String ? map['workType'] as String : '',
      location: location is String ? location : '',
      hasLocationData: location is String && location.trim().isNotEmpty,
      rating: rating is num ? rating.toDouble() : 0,
      hasRatingData: rating is num,
      reviewCount: reviewCount is num ? reviewCount.toInt() : 0,
      hasReviewCountData: reviewCount is num,
      experienceYears: experienceYears is num ? experienceYears.toInt() : 0,
      hasExperienceData: experienceYears is num,
      completedJobs: completedJobs is num ? completedJobs.toInt() : 0,
      hasCompletedJobsData: completedJobs is num,
      verificationStatus: verificationStatus is String
          ? verificationStatus
          : '',
      hasVerificationStatusData: verificationStatus is String,
      isAvailable: isAvailable is bool ? isAvailable : false,
      hasAvailabilityData: isAvailable is bool,
      hourlyRate: hourlyRate is num ? hourlyRate.toDouble() : 0.0,
      calloutFee: calloutFee is num ? calloutFee.toDouble() : 0.0,
      serviceRates: parsedServiceRates,
      activeEmergencyRequestId:
          map['activeEmergencyRequestId'] is String &&
              (map['activeEmergencyRequestId'] as String).trim().isNotEmpty
          ? map['activeEmergencyRequestId'] as String
          : null,
      workingHours: map['workingHours'] != null
          ? Map<String, dynamic>.from(map['workingHours'])
          : null,
      latitude: latitude is num ? latitude.toDouble() : null,
      longitude: longitude is num ? longitude.toDouble() : null,
      serviceRadiusKm: serviceRadiusKm is num
          ? serviceRadiusKm.toDouble()
          : null,
      createdAt: (map['createdAt'] as dynamic)?.toDate(),
      updatedAt: (map['updatedAt'] as dynamic)?.toDate(),
    );
  }
}
