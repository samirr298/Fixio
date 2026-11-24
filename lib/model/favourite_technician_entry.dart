import 'technician_model.dart';

class FavouriteTechnicianEntry {
  const FavouriteTechnicianEntry({
    required this.technicianId,
    required this.technician,
  });

  final String technicianId;
  final Technician? technician;
}
