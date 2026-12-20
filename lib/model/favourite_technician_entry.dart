import 'technician_directory_profile.dart';

class FavouriteTechnicianEntry {
  const FavouriteTechnicianEntry({
    required this.technicianId,
    required this.technician,
  });

  final String technicianId;
  final TechnicianDirectoryProfile? technician;
}
