import 'package:flutter/material.dart';

import '../model/review_model.dart';
import '../model/technician_directory_profile.dart';
import '../model/technician_model.dart';
import '../repository/technician_repository.dart';
import '../services/emergency_firestore_service.dart';
import '../utils/service_id_helper.dart';

class TechnicianViewModel extends ChangeNotifier {
  final TechnicianRepository technicianRepository;
  final EmergencyFirestoreService? _emergencyFirestoreService;

  TechnicianViewModel({
    required this.technicianRepository,
    EmergencyFirestoreService? emergencyFirestoreService,
  }) : _emergencyFirestoreService = emergencyFirestoreService;

  EmergencyFirestoreService get emergencyFirestoreService =>
      _emergencyFirestoreService ?? EmergencyFirestoreService();



  List<TechnicianDirectoryProfile> technicians = [];
  Technician? currentTechnicianProfile;

  // Working Hours state (US-31)
  Map<String, dynamic> workingHours = Technician.defaultWorkingHours();
  bool isAvailable = false;

  // Reviews state (US-47, US-48)
  List<ReviewModel> technicianReviews = [];
  bool isLoadingReviews = false;
  String? reviewsError;

  bool isLoading = false;
  bool isLoadingMoreTechnicians = false;
  bool isSavingProfile = false;
  bool isSavingHours = false;
  bool isSavingPricing = false;
  String? errorMessage;
  String? loadMoreError;
  String? nextTechnicianCursor;
  bool hasMoreTechnicians = false;
  String? _discoveryServiceId;
  double? _discoveryLatitude;
  double? _discoveryLongitude;
  int _discoveryGeneration = 0;

  Future<void> loadTechnicianReviews() async {
    isLoadingReviews = true;
    reviewsError = null;
    notifyListeners();

    try {
      technicianReviews = await emergencyFirestoreService.getTechnicianReviews();
      reviewsError = null;
    } catch (e) {
      debugPrint('LOAD TECHNICIAN REVIEWS ERROR: $e');
      reviewsError = 'Failed to load reviews. Check your connection and retry.';
    } finally {
      isLoadingReviews = false;
      notifyListeners();
    }
  }

  Future<bool> respondToReview(String requestId, String responseText) async {
    reviewsError = null;
    notifyListeners();

    try {
      await emergencyFirestoreService.respondToReview(
        requestId: requestId,
        responseText: responseText,
      );
      await loadTechnicianReviews();
      return true;
    } catch (e) {
      debugPrint('RESPOND TO REVIEW VM ERROR: $e');
      final errorStr = e
          .toString()
          .replaceAll('Exception: ', '')
          .replaceAll('ArgumentError: ', '');
      reviewsError = errorStr.isNotEmpty
          ? errorStr
          : 'Failed to submit response. Try again.';
      notifyListeners();
      return false;
    }
  }

  // Get technician profile by UID
  Future<Technician?> getTechnicianProfile(String uid) async {
    try {
      return await technicianRepository.getTechnicianById(uid);
    } catch (e) {
      debugPrint('GET TECHNICIAN PROFILE ERROR: $e');
      return null;
    }
  }

  Future<bool> addTechnicianSkills({
    required String uid,
    required Iterable<String> skillLabels,
    required String serviceCategory,
  }) async {
    isSavingProfile = true;
    errorMessage = null;
    notifyListeners();

    try {
      final technician = await technicianRepository.getTechnicianById(uid);
      if (technician == null) {
        throw StateError('Technician profile was not found.');
      }

      final addedServiceIds = skillLabels
          .map(
            (label) => ServiceIdHelper.fromSkillLabel(
              label,
              serviceCategory: serviceCategory,
            ),
          )
          .where(ServiceIdHelper.isValidServiceId)
          .toSet();
      if (addedServiceIds.isEmpty) {
        throw ArgumentError('At least one valid technician skill is required.');
      }

      final mergedServiceIds = ServiceIdHelper.canonicalizeTradeIds(
        technician.serviceIds,
      );
      for (final serviceId in addedServiceIds) {
        if (!mergedServiceIds.contains(serviceId)) {
          mergedServiceIds.add(serviceId);
        }
      }
      await technicianRepository.updateTechnicianProfile(uid, {
        'serviceIds': mergedServiceIds,
      });
      currentTechnicianProfile = technician.copyWithServiceIds(
        mergedServiceIds,
      );
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to update technician skills: $errorStr';
      debugPrint('UPDATE TECHNICIAN SKILLS ERROR: $e');
      return false;
    } finally {
      isSavingProfile = false;
      notifyListeners();
    }
  }

  Future<bool> saveTechnicianServiceIds({
    required String uid,
    required Iterable<String> serviceIds,
  }) async {
    isSavingProfile = true;
    errorMessage = null;
    notifyListeners();

    try {
      final technician = await technicianRepository.getTechnicianById(uid);
      if (technician == null) {
        throw StateError('Technician profile was not found.');
      }

      final canonicalServiceIds = ServiceIdHelper.canonicalizeTradeIds(
        serviceIds,
      );
      if (canonicalServiceIds.isEmpty) {
        throw ArgumentError(
          'At least one valid technician service is required.',
        );
      }

      await technicianRepository.updateTechnicianProfile(uid, {
        'serviceIds': canonicalServiceIds,
      });
      currentTechnicianProfile = technician.copyWithServiceIds(
        canonicalServiceIds,
      );
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to update technician services: $errorStr';
      debugPrint('UPDATE TECHNICIAN SERVICES ERROR: $e');
      return false;
    } finally {
      isSavingProfile = false;
      notifyListeners();
    }
  }

  // Load technician working hours and availability (US-31)
  Future<void> loadWorkingHours(String uid) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final technician = await technicianRepository.getTechnicianById(uid);
      if (technician != null) {
        currentTechnicianProfile = technician;
        workingHours = Map<String, dynamic>.from(technician.workingHours);
        isAvailable = technician.isAvailable;
      }
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Unable to load working hours: $errorStr';
      debugPrint('LOAD WORKING HOURS ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // Save technician working hours and availability (US-31)
  Future<bool> saveWorkingHours({
    required String uid,
    required Map<String, dynamic> hours,
    required bool availability,
  }) async {
    isSavingHours = true;
    errorMessage = null;
    notifyListeners();

    try {
      await technicianRepository.saveWorkingHours(
        uid: uid,
        workingHours: hours,
        isAvailable: availability,
      );
      workingHours = Map<String, dynamic>.from(hours);
      isAvailable = availability;
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to save working hours: $errorStr';
      debugPrint('SAVE WORKING HOURS ERROR: $e');
      return false;
    } finally {
      isSavingHours = false;
      notifyListeners();
    }
  }

  Stream<Technician?> watchTechnicianProfile(String uid) {
    return technicianRepository.watchTechnicianProfile(uid);
  }

  // Save or update professional technician onboarding profile
  Future<bool> saveTechnicianProfile(Technician technician) async {
    isSavingProfile = true;
    errorMessage = null;
    notifyListeners();

    try {
      await technicianRepository.saveTechnicianProfile(technician);
      currentTechnicianProfile = technician;
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to save technician profile: $errorStr';
      debugPrint('SAVE TECHNICIAN PROFILE ERROR: $e');
      return false;
    } finally {
      isSavingProfile = false;
      notifyListeners();
    }
  }

  // Load professional technician profile by UID
  Future<void> loadTechnicianProfile(String uid) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      currentTechnicianProfile = await technicianRepository.getTechnicianById(
        uid,
      );
      if (currentTechnicianProfile != null) {
        workingHours = Map<String, dynamic>.from(
          currentTechnicianProfile!.workingHours,
        );
        isAvailable = currentTechnicianProfile!.isAvailable;
      }
    } catch (e) {
      errorMessage = 'Unable to load technician profile.';
      debugPrint('LOAD TECHNICIAN PROFILE ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // Load all technicians
  Future<void> loadTechnicians() async {
    await _loadFirstDiscoveryPage();
  }

  Future<void> _loadFirstDiscoveryPage({
    String? serviceId,
    double? latitude,
    double? longitude,
    String failureMessage = 'Unable to load technicians.',
  }) async {
    final generation = ++_discoveryGeneration;
    isLoading = true;
    errorMessage = null;
    loadMoreError = null;
    isLoadingMoreTechnicians = false;
    nextTechnicianCursor = null;
    hasMoreTechnicians = false;
    technicians = [];
    _discoveryServiceId = serviceId;
    _discoveryLatitude = latitude;
    _discoveryLongitude = longitude;
    notifyListeners();

    try {
      final page = await technicianRepository.discoverTechnicians(
        serviceId: serviceId,
        latitude: latitude,
        longitude: longitude,
      );
      if (generation != _discoveryGeneration) return;
      technicians = page.technicians;
      if (_discoveryLatitude != null) {
        technicians.sort(_compareNearbyRecommendations);
      }
      nextTechnicianCursor = page.nextCursor;
      hasMoreTechnicians = page.hasMore;
    } catch (e) {
      if (generation != _discoveryGeneration) return;
      errorMessage = failureMessage;
      debugPrint('LOAD TECHNICIAN LIST ERROR: $e');
    } finally {
      if (generation == _discoveryGeneration) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  // Load technicians offering a particular service
  Future<void> loadTechniciansByService(String serviceId) async {
    try {
      final canonicalServiceId = ServiceIdHelper.fromName(serviceId);
      await _loadFirstDiscoveryPage(
        serviceId: canonicalServiceId,
        failureMessage: 'Unable to load matching technicians.',
      );
    } catch (e) {
      errorMessage = 'Unable to load matching technicians.';
      technicians = [];
      notifyListeners();
      debugPrint('LOAD MATCHING TECHNICIANS ERROR: $e');
    }
  }

  // Load and rank recommended technicians
  Future<void> loadRecommendedTechnicians({
    required String serviceId,
    required double customerLatitude,
    required double customerLongitude,
  }) async {
    try {
      final canonicalServiceId = ServiceIdHelper.fromName(serviceId);
      await _loadFirstDiscoveryPage(
        serviceId: canonicalServiceId,
        latitude: customerLatitude,
        longitude: customerLongitude,
        failureMessage: 'Unable to load recommended technicians.',
      );
    } catch (e) {
      technicians = [];
      errorMessage = 'Unable to load recommended technicians.';
      debugPrint('RECOMMENDATION ERROR: $e');
      notifyListeners();
    }
  }

  Future<void> loadMoreTechnicians() async {
    final cursor = nextTechnicianCursor;
    if (!hasMoreTechnicians ||
        cursor == null ||
        isLoading ||
        isLoadingMoreTechnicians) {
      return;
    }

    final generation = _discoveryGeneration;
    isLoadingMoreTechnicians = true;
    loadMoreError = null;
    notifyListeners();
    try {
      final page = await technicianRepository.discoverTechnicians(
        serviceId: _discoveryServiceId,
        latitude: _discoveryLatitude,
        longitude: _discoveryLongitude,
        cursor: cursor,
      );
      if (generation != _discoveryGeneration) return;
      final knownIds = technicians
          .map((technician) => technician.technicianId)
          .toSet();
      technicians = [
        ...technicians,
        ...page.technicians.where(
          (technician) => knownIds.add(technician.technicianId),
        ),
      ];
      nextTechnicianCursor = page.nextCursor;
      hasMoreTechnicians = page.hasMore;
      if (_discoveryLatitude != null) {
        technicians.sort(_compareNearbyRecommendations);
      }
    } catch (e) {
      if (generation != _discoveryGeneration) return;
      loadMoreError = 'Unable to load more technicians.';
      debugPrint('LOAD MORE TECHNICIANS ERROR: $e');
    } finally {
      if (generation == _discoveryGeneration) {
        isLoadingMoreTechnicians = false;
        notifyListeners();
      }
    }
  }

  int _compareNearbyRecommendations(
    TechnicianDirectoryProfile left,
    TechnicianDirectoryProfile right,
  ) {
    final scoreOrder = _recommendationScore(right)
        .compareTo(_recommendationScore(left));
    if (scoreOrder != 0) return scoreOrder;
    final distanceOrder = (left.distanceKm ?? double.infinity).compareTo(
      right.distanceKm ?? double.infinity,
    );
    return distanceOrder != 0
        ? distanceOrder
        : left.technicianId.compareTo(right.technicianId);
  }

  double _recommendationScore(TechnicianDirectoryProfile technician) {
    final rating = ((technician.rating ?? 0).clamp(0, 5) / 5) * 100;
    final distance = technician.distanceKm ?? double.infinity;
    final distanceScore = distance <= 0
        ? 100.0
        : ((1 - distance / 20) * 100).clamp(0, 100).toDouble();
    final experience = ((technician.experienceYears ?? 0) / 10 * 100)
        .clamp(0, 100)
        .toDouble();
    final completedJobs = ((technician.completedJobs ?? 0) / 100 * 100)
        .clamp(0, 100)
        .toDouble();
    return rating * 0.4 +
        distanceScore * 0.35 +
        experience * 0.15 +
        completedJobs * 0.1;
  }

  // US-30: Update Service Coverage (Location, Coordinates, Radius)
  Future<bool> updateServiceCoverage({
    required String uid,
    required double latitude,
    required double longitude,
    required String location,
    required double serviceRadiusKm,
  }) async {
    isSavingProfile = true;
    errorMessage = null;
    notifyListeners();

    try {
      await technicianRepository.updateServiceCoverage(
        uid: uid,
        latitude: latitude,
        longitude: longitude,
        location: location,
        serviceRadiusKm: serviceRadiusKm,
      );

      // Refresh currentTechnicianProfile if loaded
      final updatedProfile = await technicianRepository.getTechnicianById(uid);
      if (updatedProfile != null) {
        currentTechnicianProfile = updatedProfile;
      } else if (currentTechnicianProfile != null) {
        currentTechnicianProfile = Technician(
          id: currentTechnicianProfile!.id,
          name: currentTechnicianProfile!.name,
          phone: currentTechnicianProfile!.phone,
          serviceIds: currentTechnicianProfile!.serviceIds,
          workType: currentTechnicianProfile!.workType,
          location: location,
          rating: currentTechnicianProfile!.rating,
          reviewCount: currentTechnicianProfile!.reviewCount,
          experienceYears: currentTechnicianProfile!.experienceYears,
          completedJobs: currentTechnicianProfile!.completedJobs,
          verificationStatus: currentTechnicianProfile!.verificationStatus,
          isAvailable: currentTechnicianProfile!.isAvailable,
          workingHours: currentTechnicianProfile!.workingHours,
          latitude: latitude,
          longitude: longitude,
          serviceRadiusKm: serviceRadiusKm,
        );
      }
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      debugPrint('UPDATE SERVICE COVERAGE ERROR: $e');

      // Maintain local profile state updates for demo/permission-restricted sessions
      if (currentTechnicianProfile != null) {
        currentTechnicianProfile = Technician(
          id: currentTechnicianProfile!.id,
          name: currentTechnicianProfile!.name,
          phone: currentTechnicianProfile!.phone,
          serviceIds: currentTechnicianProfile!.serviceIds,
          workType: currentTechnicianProfile!.workType,
          location: location,
          rating: currentTechnicianProfile!.rating,
          reviewCount: currentTechnicianProfile!.reviewCount,
          experienceYears: currentTechnicianProfile!.experienceYears,
          completedJobs: currentTechnicianProfile!.completedJobs,
          verificationStatus: currentTechnicianProfile!.verificationStatus,
          isAvailable: currentTechnicianProfile!.isAvailable,
          workingHours: currentTechnicianProfile!.workingHours,
          latitude: latitude,
          longitude: longitude,
          serviceRadiusKm: serviceRadiusKm,
        );
      }

      if (errorStr.contains('permission-denied') || errorStr.contains('PERMISSION_DENIED')) {
        errorMessage = 'Updated coverage locally (Firebase permission restricted for active auth session).';
        return true;
      }

      errorMessage = 'Failed to update service coverage: $errorStr';
      return false;
    } finally {
      isSavingProfile = false;
      notifyListeners();
    }
  }

  // US-41: Save or Update Service Pricing Records
  Future<bool> saveServicePricing({
    required String uid,
    required double hourlyRate,
    required double calloutFee,
    required Map<String, double> serviceRates,
  }) async {
    isSavingPricing = true;
    errorMessage = null;
    notifyListeners();

    try {
      await technicianRepository.saveServicePricing(
        uid: uid,
        hourlyRate: hourlyRate,
        calloutFee: calloutFee,
        serviceRates: serviceRates,
      );

      final updatedProfile = await technicianRepository.getTechnicianById(uid);
      if (updatedProfile != null) {
        currentTechnicianProfile = updatedProfile;
      } else if (currentTechnicianProfile != null) {
        currentTechnicianProfile = currentTechnicianProfile!
            .copyWithServicePricing(
              newHourlyRate: hourlyRate,
              newCalloutFee: calloutFee,
              newServiceRates: serviceRates,
            );
      }
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to save service pricing: $errorStr';
      debugPrint('SAVE SERVICE PRICING ERROR: $e');
      return false;
    } finally {
      isSavingPricing = false;
      notifyListeners();
    }
  }
}
