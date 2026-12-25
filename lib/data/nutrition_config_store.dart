import 'package:shared_preferences/shared_preferences.dart';

import '../domain/nutrition_config.dart';

abstract interface class NutritionConfigStore {
  Future<NutritionConfig> read();
  Future<void> write(NutritionConfig config);
}

class LocalNutritionConfigStore implements NutritionConfigStore {
  LocalNutritionConfigStore({
    SharedPreferencesAsync? preferences,
    this.key = 'nutrition_config',
  }) : _preferences = preferences ?? SharedPreferencesAsync();

  final SharedPreferencesAsync _preferences;
  final String key;

  @override
  Future<NutritionConfig> read() async =>
      NutritionConfig.tryDecode(await _preferences.getString(key)) ??
      NutritionConfig.defaults;

  @override
  Future<void> write(NutritionConfig config) {
    config.validate();
    return _preferences.setString(key, config.encode());
  }
}
