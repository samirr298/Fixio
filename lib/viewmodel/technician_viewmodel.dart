import 'dart:math';
import 'package:flutter/material.dart';

import '../algorithms/technician_recommendation_algorithm.dart';
import '../model/booking_model.dart';
import '../model/technician_model.dart';
import '../repository/booking_repository.dart';
import '../repository/technician_repository.dart';
import '../utils/service_id_helper.dart';

class TechnicianViewModel extends ChangeNotifier {
  final TechnicianRepository technicianRepository;

  TechnicianViewModel({
    required this.technicianRepository,
  });

  List<Technician> technicians = [];
  Technician? currentTechnicianProfile;

  bool isLoading = false;
  bool isSavingProfile = false;
  String? errorMessage;

  Future<Technician?> getTechnicianProfile(String uid) {
    return technicianRepository.getTechnicianById(uid);
  }

  Stream<Technician?> watchTechnicianProfile(String uid) {
    return technicianRepository.watchTechnicianProfile(uid);
  }

  // Calculate Haversine geographic distance between two coordinates in kilometers (US-30)
  static double calculateDistanceInKm(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const double p = 0.017453292519943295; // Math.PI / 180
    final a = 0.5 -
        cos((lat2 - lat1) * p) / 2 +
        cos(lat1 * p) * cos(lat2 * p) * (1 - cos((lon2 - lon1) * p)) / 2;
    return 12742 * asin(sqrt(a)); // 2 * Earth radius (6371 km)
  }

  // US-32: Real-time stream of relevant job requests matching skills, availability, radius & status
  Stream<List<BookingModel>> watchRelevantJobRequests({
    required Technician technician,
    required BookingRepository bookingRepository,
    double? filterRadiusKm,
    Set<String>? selectedSkillFilter,
    String? workTypeFilter,
  }) {
    // Return empty stream if technician duty status is OFFLINE (US-31)
    if (!technician.isAvailable) {
      return Stream.value(<BookingModel>[]);
    }

    final effectiveRadiusKm = filterRadiusKm ?? technician.serviceRadiusKm;

    return bookingRepository.watchPendingBookings().map((bookings) {
      return bookings.where((booking) {
        // 1. Eligibility & Status check: Only unassigned pending bookings
        if (booking.status != 'pending') return false;
        if (booking.assignedTechnicianId != null &&
            booking.assignedTechnicianId != technician.id) {
          return false;
        }

        // 2. Skills Match (US-29): Compare canonical service IDs
        final canonicalBookingServiceId =
            ServiceIdHelper.fromName(booking.serviceId.isEmpty
                ? booking.category
                : booking.serviceId);

        final matchesTechnicianSkills = technician.serviceIds.any((techSkillId) {
          final canonicalTechSkillId = ServiceIdHelper.fromName(techSkillId);
          return canonicalTechSkillId == canonicalBookingServiceId ||
              techSkillId.toLowerCase().contains(canonicalBookingServiceId.toLowerCase()) ||
              canonicalBookingServiceId.toLowerCase().contains(techSkillId.toLowerCase());
        });

        if (!matchesTechnicianSkills) return false;

        // UI Skill Filter override check if specified
        if (selectedSkillFilter != null && selectedSkillFilter.isNotEmpty) {
          final matchesSelectedFilter = selectedSkillFilter.any((filter) {
            final canonicalFilter = ServiceIdHelper.fromName(filter);
            return canonicalFilter == canonicalBookingServiceId ||
                booking.category.toLowerCase().contains(filter.toLowerCase()) ||
                booking.serviceTitle.toLowerCase().contains(filter.toLowerCase());
          });
          if (!matchesSelectedFilter) return false;
        }

        // Work type filter (Emergency vs Scheduled)
        if (workTypeFilter == 'Emergency SOS' && !booking.isEmergency) {
          return false;
        }
        if (workTypeFilter == 'Scheduled' && booking.isEmergency) {
          return false;
        }

        // 3. Service Coverage Radius (US-30): Haversine Geographic Distance
        final distanceKm = calculateDistanceInKm(
          technician.latitude,
          technician.longitude,
          booking.latitude,
          booking.longitude,
        );

        if (distanceKm > effectiveRadiusKm) return false;

        return true;
      }).toList();
    });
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
      currentTechnicianProfile =
          await technicianRepository.getTechnicianById(uid);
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
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      technicians = await technicianRepository.getTechnicians();
    } catch (e) {
      errorMessage = 'Unable to load technicians.';
      debugPrint('LOAD TECHNICIAN LIST ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // Load technicians offering a particular service
  Future<void> loadTechniciansByService(String serviceId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      technicians =
          await technicianRepository.getTechniciansByService(serviceId);
    } catch (e) {
      errorMessage = 'Unable to load matching technicians.';
      debugPrint('LOAD MATCHING TECHNICIANS ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  // Load and rank recommended technicians
  Future<void> loadRecommendedTechnicians({
    required String serviceId,
    required double customerLatitude,
    required double customerLongitude,
  }) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();

    try {
      final matchingTechnicians =
          await technicianRepository.getTechniciansByService(serviceId);

      technicians = TechnicianRecommendationAlgorithm.rankTechnicians(
        technicians: matchingTechnicians,
        serviceId: serviceId,
        customerLatitude: customerLatitude,
        customerLongitude: customerLongitude,
      );
    } catch (e) {
      technicians = [];
      errorMessage = 'Unable to load recommended technicians.';
      debugPrint('RECOMMENDATION ERROR: $e');
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
