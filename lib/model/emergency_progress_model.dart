enum EmergencyProgressStep {
  requestReceived,
  technicianEnRoute,
  technicianOnSite,
  repairCompleted,
}

class EmergencyProgressModel {
  final String requestId;
  final String customerName;
  final String customerPhone;
  final String emergencyTitle;
  final String emergencyCategory;
  final String urgencyTag;
  final String serviceAddress;
  String accessNotes;

  final String specialistName;
  final String specialistTitle;
  final String specialistPhone;
  final double specialistRating;
  final bool isVerifiedPro;
  final String specialistVehicle;

  int etaMinutes;
  double distanceKm;
  EmergencyProgressStep currentStep;
  bool isCancelled;
  DateTime requestTime;
  DateTime? lastUpdated;

  EmergencyProgressModel({
    required this.requestId,
    required this.customerName,
    required this.customerPhone,
    required this.emergencyTitle,
    required this.emergencyCategory,
    this.urgencyTag = 'SOS 24/7',
    required this.serviceAddress,
    required this.accessNotes,
    required this.specialistName,
    required this.specialistTitle,
    required this.specialistPhone,
    required this.specialistRating,
    this.isVerifiedPro = true,
    required this.specialistVehicle,
    required this.etaMinutes,
    required this.distanceKm,
    this.currentStep = EmergencyProgressStep.technicianEnRoute,
    this.isCancelled = false,
    required this.requestTime,
    this.lastUpdated,
  });

  EmergencyProgressModel copyWith({
    String? accessNotes,
    int? etaMinutes,
    double? distanceKm,
    EmergencyProgressStep? currentStep,
    bool? isCancelled,
    DateTime? lastUpdated,
  }) {
    return EmergencyProgressModel(
      requestId: requestId,
      customerName: customerName,
      customerPhone: customerPhone,
      emergencyTitle: emergencyTitle,
      emergencyCategory: emergencyCategory,
      urgencyTag: urgencyTag,
      serviceAddress: serviceAddress,
      accessNotes: accessNotes ?? this.accessNotes,
      specialistName: specialistName,
      specialistTitle: specialistTitle,
      specialistPhone: specialistPhone,
      specialistRating: specialistRating,
      isVerifiedPro: isVerifiedPro,
      specialistVehicle: specialistVehicle,
      etaMinutes: etaMinutes ?? this.etaMinutes,
      distanceKm: distanceKm ?? this.distanceKm,
      currentStep: currentStep ?? this.currentStep,
      isCancelled: isCancelled ?? this.isCancelled,
      requestTime: requestTime,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}

// Initial active emergency SOS request sample data
EmergencyProgressModel getActiveEmergencyRequest() {
  final now = DateTime.now();
  return EmergencyProgressModel(
    requestId: 'SOS-99120',
    customerName: 'Agrim Shrestha',
    customerPhone: '+977 9801234567',
    emergencyTitle: 'Major Water Pipe Burst & Burst Leak',
    emergencyCategory: 'Plumbing Emergency',
    urgencyTag: 'SOS 24/7',
    serviceAddress: 'Downtown Apt 4B, Kathmandu',
    accessNotes: 'Main water valve shut off in hallway; take elevator to 4th floor.',
    specialistName: 'Navam Shrestha',
    specialistTitle: 'Master Emergency Plumber',
    specialistPhone: '+977 9841122334',
    specialistRating: 4.9,
    isVerifiedPro: true,
    specialistVehicle: 'Red Service Bike (Ba 2 Pa 4021)',
    etaMinutes: 18,
    distanceKm: 2.4,
    currentStep: EmergencyProgressStep.technicianEnRoute,
    requestTime: now.subtract(const Duration(minutes: 12)),
  );
}
