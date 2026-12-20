import '../model/technician_model.dart';

abstract class FavouriteRepository {
  Future<void> addFavourite(String customerId, Technician technician);
  Future<void> removeFavourite(String customerId, String technicianId);
  Stream<List<String>> watchFavouriteIds(String customerId);
}
