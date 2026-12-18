import 'package:flutter/material.dart';

import '../algorithms/technician_recommendation_algorithm.dart';
import '../model/technician_model.dart';
import '../repository/technician_repository.dart';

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
      }
      return true;
    } catch (e) {
      final errorStr = e.toString().replaceAll('Exception: ', '');
      errorMessage = 'Failed to update service coverage: $errorStr';
      debugPrint('UPDATE SERVICE COVERAGE ERROR: $e');
      return false;
    } finally {
      isSavingProfile = false;
      notifyListeners();
    }
  }
}
