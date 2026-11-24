import '../model/technician_model.dart';
import '../model/favourite_technician_entry.dart';

abstract class FavouriteRepository {
  Future<void> addFavourite(String customerId, Technician technician);
  Future<void> removeFavourite(String customerId, String technicianId);
  Stream<List<String>> watchFavouriteIds(String customerId);
  Stream<List<FavouriteTechnicianEntry>> watchFavouriteTechnicians(
    String customerId,
  );
}
