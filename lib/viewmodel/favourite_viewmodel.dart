import 'package:flutter/material.dart';

import '../model/favourite_technician_entry.dart';
import '../model/technician_directory_profile.dart';
import '../repository/favourite_repository.dart';

class FavouriteViewModel extends ChangeNotifier {
  final FavouriteRepository favouriteRepository;

  FavouriteViewModel({required this.favouriteRepository});

  bool isLoading = false;
  String? errorMessage;

  Stream<List<String>> watchFavouriteIds(String customerId) {
    return favouriteRepository.watchFavouriteIds(customerId);
  }

  Stream<List<FavouriteTechnicianEntry>> watchFavouriteTechnicians(
    String customerId,
  ) {
    return favouriteRepository.watchFavouriteTechnicians(customerId);
  }

  Future<bool> toggleFavourite(
    String customerId,
    TechnicianDirectoryProfile technician,
    bool isFavourite,
  ) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      if (isFavourite) {
        await favouriteRepository.removeFavourite(
          customerId,
          technician.technicianId,
        );
      } else {
        await favouriteRepository.addFavourite(customerId, technician);
      }
      return true;
    } catch (e) {
      errorMessage = 'Unable to update favourite: $e';
      debugPrint('TOGGLE FAVOURITE ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> removeFavourite(String customerId, String technicianId) async {
    isLoading = true;
    errorMessage = null;
    notifyListeners();
    try {
      await favouriteRepository.removeFavourite(customerId, technicianId);
      return true;
    } catch (e) {
      errorMessage = 'Unable to remove favourite: $e';
      debugPrint('REMOVE FAVOURITE ERROR: $e');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }
}
