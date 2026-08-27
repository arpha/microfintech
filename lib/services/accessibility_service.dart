import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

enum FontSizeOption {
  normal,
  large,
  extraLarge,
}

class AccessibilityService extends ChangeNotifier {
  static final AccessibilityService _instance = AccessibilityService._internal();
  factory AccessibilityService() => _instance;
  AccessibilityService._internal();

  static AccessibilityService get instance => _instance;

  FontSizeOption _fontSizeOption = FontSizeOption.normal;
  FontSizeOption get fontSizeOption => _fontSizeOption;

  double get textScaleFactor {
    switch (_fontSizeOption) {
      case FontSizeOption.normal:
        return 1.0;
      case FontSizeOption.large:
        return 1.15;
      case FontSizeOption.extraLarge:
        return 1.3;
    }
  }

  String get fontSizeLabel {
    switch (_fontSizeOption) {
      case FontSizeOption.normal:
        return 'Normal';
      case FontSizeOption.large:
        return 'Besar';
      case FontSizeOption.extraLarge:
        return 'Sangat Besar';
    }
  }

  Future<void> initialize() async {
    final prefs = await SharedPreferences.getInstance();
    final savedValue = prefs.getString('font_size_option');
    if (savedValue != null) {
      _fontSizeOption = FontSizeOption.values.firstWhere(
        (e) => e.name == savedValue,
        orElse: () => FontSizeOption.normal,
      );
      notifyListeners();
    }
  }

  Future<void> setFontSize(FontSizeOption option) async {
    _fontSizeOption = option;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('font_size_option', option.name);
    notifyListeners();
  }

  // Check if onboarding has been seen
  static Future<bool> hasSeenOnboarding() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool('has_seen_onboarding') ?? false;
  }
}
