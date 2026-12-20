import 'dart:math';

import '../model/technician_model.dart';
import '../utils/service_id_helper.dart';

class TechnicianRecommendationAlgorithm {
  // Scoring weights (US-17)
  static const double ratingWeight = 0.40;
  static const double distanceWeight = 0.35;
  static const double experienceWeight = 0.15;
  static const double completedJobsWeight = 0.10;

  static bool isValidCoordinate(double lat, double lng) {
    return lat.isFinite &&
        lng.isFinite &&
        lat >= -90 &&
        lat <= 90 &&
        lng >= -180 &&
        lng <= 180;
  }

  // Calculate final recommendation score
  static double calculateRecommendationScore({
    required Technician technician,
    required double customerLatitude,
    required double customerLongitude,
  }) {
    final distance = calculateDistance(
      customerLatitude: customerLatitude,
      customerLongitude: customerLongitude,
      technicianLatitude: technician.latitude,
      technicianLongitude: technician.longitude,
    );

    final ratingScore = calculateRatingScore(technician.rating);
    final distanceScore = calculateDistanceScore(distance);
    final experienceScore = calculateExperienceScore(
      technician.experienceYears,
    );
    final jobsScore = calculateCompletedJobsScore(technician.completedJobs);

    final finalScore =
        (ratingScore * ratingWeight) +
        (distanceScore * distanceWeight) +
        (experienceScore * experienceWeight) +
        (jobsScore * completedJobsWeight);

    return finalScore;
  }

  // Filter and rank technicians with rigorous coordinate and radius validation
  static List<Technician> rankTechnicians({
    required List<Technician> technicians,
    required String serviceId,
    required double customerLatitude,
    required double customerLongitude,
  }) {
    if (!isValidCoordinate(customerLatitude, customerLongitude)) {
      return []; // Reject invalid customer coordinates
    }
    final canonicalServiceId = ServiceIdHelper.fromName(serviceId);
    if (!ServiceIdHelper.isValidServiceId(canonicalServiceId)) {
      return [];
    }

    // Eligibility filter
    final eligibleTechnicians = technicians.where((technician) {
      final canonicalTechnicianServiceIds = technician.serviceIds
          .map(ServiceIdHelper.fromName)
          .where(ServiceIdHelper.isValidServiceId)
          .toSet();
      if (!canonicalTechnicianServiceIds.contains(canonicalServiceId)) {
        return false;
      }
      if (!technician.isVerified) {
        return false;
      }
      if (!technician.isAvailable) {
        return false;
      }
      if (technician.activeEmergencyRequestId != null) {
        return false;
      }
      if (!technician.hasValidCoordinates) {
        return false;
      }
      if (!technician.hasValidServiceRadius) {
        return false;
      }
      if (!isValidCoordinate(technician.latitude, technician.longitude)) {
        return false;
      }

      final distance = calculateDistance(
        customerLatitude: customerLatitude,
        customerLongitude: customerLongitude,
        technicianLatitude: technician.latitude,
        technicianLongitude: technician.longitude,
      );

      return distance <= technician.serviceRadiusKm;
    }).toList();

    // Calculate scores and sort descending
    final scoredTechnicians = eligibleTechnicians.map((technician) {
      final score = calculateRecommendationScore(
        technician: technician,
        customerLatitude: customerLatitude,
        customerLongitude: customerLongitude,
      );

      return MapEntry(technician, score);
    }).toList();

    scoredTechnicians.sort((a, b) => b.value.compareTo(a.value));

    return scoredTechnicians.map((entry) => entry.key).toList();
  }

  // Calculate rating score
  static double calculateRatingScore(double rating) {
    final normalizedRating = rating.clamp(0.0, 5.0);
    return (normalizedRating / 5.0 * 100).toDouble();
  }

  // Calculate distance score
  static double calculateDistanceScore(double distance) {
    if (distance <= 0) return 100;

    const double maximumDistance = 20;

    final score = (1 - (distance / maximumDistance)) * 100;

    return score.clamp(0.0, 100.0).toDouble();
  }

  // Calculate experience score
  static double calculateExperienceScore(int experienceYears) {
    const int maximumExperience = 10;

    final score = (experienceYears / maximumExperience) * 100;

    return score.clamp(0.0, 100.0).toDouble();
  }

  // Calculate completed jobs score
  static double calculateCompletedJobsScore(int completedJobs) {
    const int maximumJobs = 100;

    final score = (completedJobs / maximumJobs) * 100;

    return score.clamp(0.0, 100.0).toDouble();
  }

  // Calculate geographical distance using Haversine formula
  static double calculateDistance({
    required double customerLatitude,
    required double customerLongitude,
    required double technicianLatitude,
    required double technicianLongitude,
  }) {
    const double earthRadius = 6371;

    final latDifference = _toRadians(technicianLatitude - customerLatitude);
    final lonDifference = _toRadians(technicianLongitude - customerLongitude);

    final a =
        pow(sin(latDifference / 2), 2) +
        cos(_toRadians(customerLatitude)) *
            cos(_toRadians(technicianLatitude)) *
            pow(sin(lonDifference / 2), 2);

    final c = 2 * atan2(sqrt(a), sqrt(1 - a));

    return earthRadius * c;
  }

  // Convert degrees to radians
  static double _toRadians(double degree) {
    return degree * pi / 180;
  }
}
