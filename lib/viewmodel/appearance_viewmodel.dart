import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AppearanceViewModel extends ChangeNotifier {
  AppearanceViewModel(this._preferences);

  static const _scaleKey = 'fixio_text_scale';

  final SharedPreferences _preferences;
  double _textScale = 1;

  double get textScale => _textScale;

  void load() {
    _textScale = (_preferences.getDouble(_scaleKey) ?? 1).clamp(0.85, 1.25);
  }

  Future<void> setTextScale(double value) async {
    _textScale = value.clamp(0.85, 1.25);
    await _preferences.setDouble(_scaleKey, _textScale);
    notifyListeners();
  }
}
