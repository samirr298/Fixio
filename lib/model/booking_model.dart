import 'package:cloud_firestore/cloud_firestore.dart';

import '../utils/service_id_helper.dart';

class BookingModel {
  final String id;
  final String customerId;
  final String customerName;
  final String customerPhone;
  final String serviceId;
  final String serviceName;
  final String serviceTitle;
  final String category;
  final String description;
  final String address;
  final double? latitude;
  final double? longitude;
  final DateTime? appointmentDate;
  final String? appointmentDateKey;
  final String appointmentTime;
  final String
  status; // 'pending', 'assigned', 'accepted', 'completed', 'cancelled'
  final bool hasStatusData;
  final String? assignedTechnicianId;
  final String? preferredTechnicianId;
  final String? preferredTechnicianStatus;
  final String? dispatchStatus;
  final List<String> offeredTechnicianIds;
  final bool isEmergency;
  final bool hasEmergencyData;
  final String? payoutRate;
  final double? estimatedTotalNpr;
  final int? estimatedTotalPaisa;
  final int? customerBudgetPaisa;
  final Map<String, dynamic>? pricingSnapshot;
  final String? estimatedCostBasis;
  final String? problemId;
  final String? problemName;
  final String? problemDescription;
  final List<String> photoUrls;
  final double? estimatedMinPrice;
  final double? estimatedMaxPrice;
  final double? quotedLabourPrice;
  final double? confirmedLabourPrice;
  final String? pricingStatus;
  final DateTime? createdAt;
  final String accessNotes;
  final String? rescheduleReason;
  final String? schedulingConflictReason;
  final String? schedulingConflictStatus;
  final String? schedulingConflictProposedDateKey;
  final String? schedulingConflictProposedTime;
  final String? schedulingConflictId;
  final bool technicianCompleted;
  final bool customerCompleted;
  final DateTime? technicianCompletedAt;
  final DateTime? customerCompletedAt;
  final DateTime? completedAt;
  final String? disputeReason;
  final DateTime? disputedAt;

  BookingModel({
    required this.id,
    required this.customerId,
    required this.customerName,
    required this.customerPhone,
    required this.serviceId,
    required this.serviceName,
    required this.serviceTitle,
    required this.category,
    required this.description,
    required this.address,
    this.latitude,
    this.longitude,
    required this.appointmentDate,
    this.appointmentDateKey,
    required this.appointmentTime,
    this.status = 'pending',
    this.hasStatusData = true,
    this.assignedTechnicianId,
    this.preferredTechnicianId,
    this.preferredTechnicianStatus,
    this.dispatchStatus,
    this.offeredTechnicianIds = const [],
    this.isEmergency = false,
    this.hasEmergencyData = true,
    this.payoutRate,
    this.estimatedTotalNpr,
    this.estimatedTotalPaisa,
    this.customerBudgetPaisa,
    this.pricingSnapshot,
    this.estimatedCostBasis,
    this.problemId,
    this.problemName,
    this.problemDescription,
    this.photoUrls = const [],
    this.estimatedMinPrice,
    this.estimatedMaxPrice,
    this.quotedLabourPrice,
    this.confirmedLabourPrice,
    this.pricingStatus,
    this.createdAt,
    this.accessNotes = '',
    this.rescheduleReason,
    this.schedulingConflictReason,
    this.schedulingConflictStatus,
    this.schedulingConflictProposedDateKey,
    this.schedulingConflictProposedTime,
    this.schedulingConflictId,
    this.technicianCompleted = false,
    this.customerCompleted = false,
    this.technicianCompletedAt,
    this.customerCompletedAt,
    this.completedAt,
    this.disputeReason,
    this.disputedAt,
  });

  bool get hasValidCoordinates =>
      latitude != null &&
      longitude != null &&
      latitude!.isFinite &&
      longitude!.isFinite &&
      latitude! >= -90 &&
      latitude! <= 90 &&
      longitude! >= -180 &&
      longitude! <= 180;

  String get serviceDisplayName {
    final canonicalName = ServiceIdHelper.canonicalTradeNames[serviceId];
    if (canonicalName != null) return canonicalName;
    if (serviceTitle.trim().isNotEmpty) return serviceTitle.trim();
    return serviceName.trim();
  }

  String? get stableAppointmentDateKey {
    if (appointmentDateKey != null && appointmentDateKey!.isNotEmpty) {
      return appointmentDateKey;
    }
    final date = appointmentDate;
    if (date == null) return null;
    return '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
  }

  void validateForCreation() {
    if (customerId.trim().isEmpty ||
        customerName.trim().isEmpty ||
        customerPhone.trim().isEmpty) {
      throw ArgumentError('Customer profile details are required.');
    }
    if (!ServiceIdHelper.canonicalTradeIds.contains(serviceId) ||
        serviceName.trim().isEmpty) {
      throw ArgumentError('A valid canonical service must be selected.');
    }
    if (description.trim().length < 10) {
      throw ArgumentError(
        'A description of at least 10 characters is required.',
      );
    }
    if (problemId != null &&
        (!problemId!.startsWith('${serviceId}_') ||
            problemName == null ||
            problemName!.trim().isEmpty)) {
      throw ArgumentError('The selected problem must match the service.');
    }
    if (address.trim().isEmpty) {
      throw ArgumentError('A service address is required.');
    }
    if (!hasValidCoordinates) {
      throw ArgumentError('A valid customer location is required.');
    }
    if (appointmentDate == null || appointmentTime.trim().isEmpty) {
      throw ArgumentError('An appointment date and time are required.');
    }
    if (preferredTechnicianId != null &&
        preferredTechnicianId!.trim().isEmpty) {
      throw ArgumentError('A preferred technician ID cannot be empty.');
    }
    if (customerBudgetPaisa != null &&
        (customerBudgetPaisa! < 0 || customerBudgetPaisa! > 9007199254740991)) {
      throw ArgumentError('The proposed budget must be a valid NPR amount.');
    }
    if (photoUrls.length > 5 ||
        photoUrls.any((url) {
          final parsed = Uri.tryParse(url);
          return parsed == null ||
              parsed.scheme != 'https' ||
              parsed.host != 'res.cloudinary.com' ||
              !parsed.path.contains('/image/upload/');
        })) {
      throw ArgumentError('Booking photos must be secure Cloudinary URLs.');
    }
    if (estimatedMinPrice != null &&
        (!estimatedMinPrice!.isFinite || estimatedMinPrice! < 0)) {
      throw ArgumentError('The minimum labour estimate must be valid.');
    }
    if (estimatedMaxPrice != null &&
        (!estimatedMaxPrice!.isFinite ||
            estimatedMaxPrice! < (estimatedMinPrice ?? 0))) {
      throw ArgumentError('The maximum labour estimate must be valid.');
    }
    if ((estimatedMinPrice == null) != (estimatedMaxPrice == null)) {
      throw ArgumentError('Both labour estimate bounds must be provided.');
    }
    if (problemId?.endsWith('_other') == true &&
        pricingStatus != 'pendingInspection') {
      throw ArgumentError('Other problems must await technician inspection.');
    }
    if (confirmedLabourPrice != null &&
        (!confirmedLabourPrice!.isFinite || confirmedLabourPrice! <= 0)) {
      throw ArgumentError('The confirmed labour price must be valid.');
    }
    if (pricingStatus != null &&
        !const {
          'estimated',
          'pendingInspection',
          'quotationPendingApproval',
          'confirmed',
          'rejected',
        }.contains(pricingStatus)) {
      throw ArgumentError('The booking pricing status is invalid.');
    }
  }

  Map<String, dynamic> toMap() {
    if (!ServiceIdHelper.canonicalTradeIds.contains(serviceId)) {
      throw ArgumentError.value(
        serviceId,
        'serviceId',
        'Booking service ID must be a canonical trade ID',
      );
    }
    if (serviceName.trim().isEmpty) {
      throw ArgumentError.value(
        serviceName,
        'serviceName',
        'Booking service name cannot be empty',
      );
    }

    final map = <String, dynamic>{
      'customerId': customerId,
      'serviceId': serviceId,
      'serviceName': serviceName,
      'serviceTitle': serviceTitle,
      'assignedTechnicianId': assignedTechnicianId,
    };
    if (preferredTechnicianId != null) {
      map['preferredTechnicianId'] = preferredTechnicianId;
    }
    if (hasStatusData) map['status'] = status;
    if (hasEmergencyData) map['isEmergency'] = isEmergency;
    if (customerName.trim().isNotEmpty) map['customerName'] = customerName;
    if (customerPhone.trim().isNotEmpty) map['customerPhone'] = customerPhone;
    if (category.trim().isNotEmpty) map['category'] = category;
    if (description.trim().isNotEmpty) map['description'] = description;
    if (address.trim().isNotEmpty) map['address'] = address;
    if (accessNotes.trim().isNotEmpty) map['accessNotes'] = accessNotes;
    if (rescheduleReason != null && rescheduleReason!.trim().isNotEmpty) {
      map['rescheduleReason'] = rescheduleReason;
    }
    if (schedulingConflictReason != null &&
        schedulingConflictReason!.trim().isNotEmpty) {
      map['schedulingConflictReason'] = schedulingConflictReason;
    }
    if (schedulingConflictStatus != null &&
        schedulingConflictStatus!.trim().isNotEmpty) {
      map['schedulingConflictStatus'] = schedulingConflictStatus;
    }
    if (schedulingConflictProposedDateKey != null) {
      map['schedulingConflictProposedDateKey'] =
          schedulingConflictProposedDateKey;
    }
    if (schedulingConflictProposedTime != null) {
      map['schedulingConflictProposedTime'] = schedulingConflictProposedTime;
    }
    if (latitude != null) map['latitude'] = latitude;
    if (longitude != null) map['longitude'] = longitude;
    if (appointmentDate != null) {
      map['appointmentDate'] = Timestamp.fromDate(appointmentDate!);
      map['appointmentDateKey'] = stableAppointmentDateKey;
    }
    if (appointmentTime.trim().isNotEmpty) {
      map['appointmentTime'] = appointmentTime;
    }
    if (payoutRate != null && payoutRate!.trim().isNotEmpty) {
      map['payoutRate'] = payoutRate;
    }
    if (estimatedTotalNpr != null) {
      map['estimatedTotalNpr'] = estimatedTotalNpr;
    }
    if (customerBudgetPaisa != null) {
      map['customerBudgetPaisa'] = customerBudgetPaisa;
    }
    if (problemId != null) map['problemId'] = problemId;
    if (problemName != null) map['problemName'] = problemName;
    if (problemDescription != null) {
      map['problemDescription'] = problemDescription;
    }
    if (photoUrls.isNotEmpty) map['photoUrls'] = photoUrls;
    if (estimatedMinPrice != null) {
      map['estimatedMinPrice'] = estimatedMinPrice;
    }
    if (estimatedMaxPrice != null) {
      map['estimatedMaxPrice'] = estimatedMaxPrice;
    }
    if (quotedLabourPrice != null) {
      map['quotedLabourPrice'] = quotedLabourPrice;
    }
    if (confirmedLabourPrice != null) {
      map['confirmedLabourPrice'] = confirmedLabourPrice;
    }
    if (pricingStatus != null) map['pricingStatus'] = pricingStatus;
    if (createdAt != null) {
      map['createdAt'] = Timestamp.fromDate(createdAt!);
    }
    return map;
  }

  factory BookingModel.fromMap(String id, Map<String, dynamic> map) {
    DateTime? parseDate(dynamic value) {
      if (value is Timestamp) return value.toDate();
      if (value is String) return DateTime.tryParse(value);
      return null;
    }

    final status = map['status'];
    final isEmergency = map['isEmergency'];

    return BookingModel(
      id: id,
      customerId: map['customerId'] is String
          ? map['customerId'] as String
          : '',
      customerName: map['customerName'] is String
          ? map['customerName'] as String
          : '',
      customerPhone: map['customerPhone'] is String
          ? map['customerPhone'] as String
          : '',
      serviceId: map['serviceId'] is String ? map['serviceId'] as String : '',
      serviceName: map['serviceName'] is String
          ? map['serviceName'] as String
          : (map['serviceTitle'] is String
                ? map['serviceTitle'] as String
                : ''),
      serviceTitle: map['serviceTitle'] is String
          ? map['serviceTitle'] as String
          : (map['serviceName'] is String ? map['serviceName'] as String : ''),
      category: map['category'] is String ? map['category'] as String : '',
      description: map['description'] is String
          ? map['description'] as String
          : '',
      address: map['address'] is String ? map['address'] as String : '',
      latitude: map['latitude'] is num
          ? (map['latitude'] as num).toDouble()
          : null,
      longitude: map['longitude'] is num
          ? (map['longitude'] as num).toDouble()
          : null,
      appointmentDate: parseDate(map['appointmentDate']),
      appointmentDateKey: map['appointmentDateKey'] is String
          ? map['appointmentDateKey'] as String
          : null,
      appointmentTime: map['appointmentTime'] is String
          ? map['appointmentTime'] as String
          : '',
      status: status is String ? status : '',
      hasStatusData: status is String && status.trim().isNotEmpty,
      assignedTechnicianId: map['assignedTechnicianId'],
      preferredTechnicianId: map['preferredTechnicianId'] is String
          ? map['preferredTechnicianId'] as String
          : null,
      preferredTechnicianStatus: map['preferredTechnicianStatus'] is String
          ? map['preferredTechnicianStatus'] as String
          : null,
      dispatchStatus: map['dispatchStatus'] is String
          ? map['dispatchStatus'] as String
          : null,
      offeredTechnicianIds: map['offeredTechnicianIds'] is List
          ? (map['offeredTechnicianIds'] as List).whereType<String>().toList(
              growable: false,
            )
          : const [],
      isEmergency: isEmergency is bool ? isEmergency : false,
      hasEmergencyData: isEmergency is bool,
      payoutRate: map['payoutRate'] is String
          ? map['payoutRate'] as String
          : null,
      estimatedTotalNpr: map['estimatedTotalNpr'] is num
          ? (map['estimatedTotalNpr'] as num).toDouble()
          : null,
      estimatedTotalPaisa: map['estimatedTotalPaisa'] is int
          ? map['estimatedTotalPaisa'] as int
          : null,
      customerBudgetPaisa: map['customerBudgetPaisa'] is int
          ? map['customerBudgetPaisa'] as int
          : null,
      pricingSnapshot: map['pricingSnapshot'] is Map
          ? Map<String, dynamic>.from(map['pricingSnapshot'] as Map)
          : null,
      estimatedCostBasis: map['estimatedCostBasis'] is String
          ? map['estimatedCostBasis'] as String
          : null,
      problemId: map['problemId'] is String ? map['problemId'] as String : null,
      problemName: map['problemName'] is String
          ? map['problemName'] as String
          : null,
      problemDescription: map['problemDescription'] is String
          ? map['problemDescription'] as String
          : null,
      photoUrls: map['photoUrls'] is List
          ? (map['photoUrls'] as List).whereType<String>().toList(
              growable: false,
            )
          : const [],
      estimatedMinPrice: map['estimatedMinPrice'] is num
          ? (map['estimatedMinPrice'] as num).toDouble()
          : null,
      estimatedMaxPrice: map['estimatedMaxPrice'] is num
          ? (map['estimatedMaxPrice'] as num).toDouble()
          : null,
      quotedLabourPrice: map['quotedLabourPrice'] is num
          ? (map['quotedLabourPrice'] as num).toDouble()
          : null,
      confirmedLabourPrice: map['confirmedLabourPrice'] is num
          ? (map['confirmedLabourPrice'] as num).toDouble()
          : null,
      pricingStatus: map['pricingStatus'] is String
          ? map['pricingStatus'] as String
          : null,
      createdAt: parseDate(map['createdAt']),
      accessNotes: map['accessNotes'] is String
          ? map['accessNotes'] as String
          : '',
      rescheduleReason: map['rescheduleReason'] is String
          ? map['rescheduleReason'] as String
          : null,
      schedulingConflictReason: map['schedulingConflictReason'] is String
          ? map['schedulingConflictReason'] as String
          : null,
      schedulingConflictStatus: map['schedulingConflictStatus'] is String
          ? map['schedulingConflictStatus'] as String
          : null,
      schedulingConflictProposedDateKey:
          map['schedulingConflictProposedDateKey'] is String
          ? map['schedulingConflictProposedDateKey'] as String
          : null,
      schedulingConflictProposedTime:
          map['schedulingConflictProposedTime'] is String
          ? map['schedulingConflictProposedTime'] as String
          : null,
      schedulingConflictId: map['schedulingConflictId'] is String
          ? map['schedulingConflictId'] as String
          : null,
      technicianCompleted: map['technicianCompleted'] == true,
      customerCompleted: map['customerCompleted'] == true,
      technicianCompletedAt: parseDate(map['technicianCompletedAt']),
      customerCompletedAt: parseDate(map['customerCompletedAt']),
      completedAt: parseDate(map['completedAt']),
      disputeReason: map['disputeReason'] is String
          ? map['disputeReason'] as String
          : null,
      disputedAt: parseDate(map['disputedAt']),
    );
  }
}

class BookingDraft {
  final String serviceName;
  final String description;
  final String address;
  final String accessNotes;
  final double latitude;
  final double longitude;
  final String? preferredTechnicianId;
  final int? customerBudgetPaisa;
  final String? problemId;
  final String? problemName;

  const BookingDraft({
    required this.serviceName,
    required this.description,
    required this.address,
    required this.accessNotes,
    required this.latitude,
    required this.longitude,
    this.preferredTechnicianId,
    this.customerBudgetPaisa,
    this.problemId,
    this.problemName,
  });

  String get serviceId => ServiceIdHelper.fromName(serviceName);

  void validate() {
    if (!ServiceIdHelper.canonicalTradeIds.contains(serviceId)) {
      throw ArgumentError('A valid canonical service must be selected.');
    }
    if (description.trim().length < 10) {
      throw ArgumentError(
        'A description of at least 10 characters is required.',
      );
    }
    if (address.trim().isEmpty) {
      throw ArgumentError('A service address is required.');
    }
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180) {
      throw ArgumentError('A valid customer location is required.');
    }
    if (preferredTechnicianId != null &&
        preferredTechnicianId!.trim().isEmpty) {
      throw ArgumentError('A preferred technician ID cannot be empty.');
    }
    if (customerBudgetPaisa != null &&
        (customerBudgetPaisa! < 0 || customerBudgetPaisa! > 9007199254740991)) {
      throw ArgumentError('The proposed budget must be a valid NPR amount.');
    }
    if (problemId != null &&
        (problemName == null || problemName!.trim().isEmpty)) {
      throw ArgumentError('A selected service problem must have a name.');
    }
  }

  BookingModel toBooking({
    required String id,
    required String customerId,
    required String customerName,
    required String customerPhone,
    required DateTime appointmentDate,
    required String appointmentTime,
    DateTime? createdAt,
    List<String>? photoUrls,
    double? estimatedMinPrice,
    double? estimatedMaxPrice,
  }) {
    validate();
    final displayServiceName = serviceName.trim();
    return BookingModel(
      id: id,
      customerId: customerId,
      customerName: customerName,
      customerPhone: customerPhone,
      serviceId: serviceId,
      serviceName: displayServiceName,
      serviceTitle: displayServiceName,
      category: displayServiceName,
      description: description.trim(),
      address: address.trim(),
      accessNotes: accessNotes.trim(),
      latitude: latitude,
      longitude: longitude,
      appointmentDate: appointmentDate,
      appointmentTime: appointmentTime.trim(),
      createdAt: createdAt,
      preferredTechnicianId: preferredTechnicianId,
      customerBudgetPaisa: customerBudgetPaisa,
      problemId: problemId,
      problemName: problemName,
      problemDescription: problemId?.endsWith('_other') == true
          ? description.trim()
          : null,
      photoUrls: photoUrls ?? const [],
      estimatedMinPrice: estimatedMinPrice,
      estimatedMaxPrice: estimatedMaxPrice,
      pricingStatus: problemId == null
          ? null
          : problemId!.endsWith('_other')
          ? 'pendingInspection'
          : 'estimated',
    );
  }
}
