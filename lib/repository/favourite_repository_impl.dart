import '../model/favourite_technician_entry.dart';
import '../model/technician_directory_profile.dart';
import '../services/favourite_firestore_service.dart';
import 'favourite_repository.dart';

class FavouriteRepositoryImpl implements FavouriteRepository {
  final FavouriteFirestoreService _firestoreService;

  FavouriteRepositoryImpl(this._firestoreService);

  @override
  Future<void> addFavourite(
    String customerId,
    TechnicianDirectoryProfile technician,
  ) {
    return _firestoreService.addFavourite(customerId, technician);
  }

  @override
  Future<void> removeFavourite(String customerId, String technicianId) {
    return _firestoreService.removeFavourite(customerId, technicianId);
  }

  @override
  Stream<List<String>> watchFavouriteIds(String customerId) {
    return _firestoreService.watchFavouriteIds(customerId);
  }

  @override
  Stream<List<FavouriteTechnicianEntry>> watchFavouriteTechnicians(
    String customerId,
  ) {
    return _firestoreService.watchFavouriteTechnicians(customerId);
  }
}
