import 'package:flutter/material.dart';
import '../model/technician_model.dart';
import '../repository/favourite_repository.dart';

class FavouriteViewModel extends ChangeNotifier {
  final FavouriteRepository favouriteRepository;

  FavouriteViewModel({required this.favouriteRepository});

  bool isLoading = false;
  String? errorMessage;

  Future<void> toggleFavourite(String customerId, Technician technician, bool isFavourite) async {
    try {
      if (isFavourite) {
        await favouriteRepository.removeFavourite(customerId, technician.id);
      } else {
        await favouriteRepository.addFavourite(customerId, technician);
      }
      notifyListeners();
    } catch (e) {
      debugPrint('TOGGLE FAVOURITE ERROR: $e');
    }
  }
}
