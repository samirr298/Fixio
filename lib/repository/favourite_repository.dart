import '../model/favourite_technician_entry.dart';
import '../model/technician_directory_profile.dart';

abstract class FavouriteRepository {
  Future<void> addFavourite(
    String customerId,
    TechnicianDirectoryProfile technician,
  );
  Future<void> removeFavourite(String customerId, String technicianId);
  Stream<List<String>> watchFavouriteIds(String customerId);
  Stream<List<FavouriteTechnicianEntry>> watchFavouriteTechnicians(
    String customerId,
  );
}
