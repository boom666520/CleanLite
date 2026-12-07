import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 全局状态：待删篮 + 收藏清单，都落在本地 SharedPreferences。
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  static const _kBasket = 'cleanlite.pending.delete';
  static const _kFav = 'cleanlite.favorites';
  static const _kKeepOriginal = 'cleanlite.crop.keepOriginal';
  static const _kShowFavTab = 'cleanlite.tab.showFavorites';

  final List<String> basket = <String>[];
  final Set<String> favorites = <String>{};

  /// 裁剪后是否保留原照片，默认保留。
  bool keepOriginal = true;

  /// 底部是否显示「收藏」入口，默认显示。
  bool showFavoritesTab = true;

  SharedPreferences? _sp;

  Future<void> init() async {
    _sp = await SharedPreferences.getInstance();
    basket
      ..clear()
      ..addAll(_sp?.getStringList(_kBasket) ?? const <String>[]);
    favorites
      ..clear()
      ..addAll(_sp?.getStringList(_kFav) ?? const <String>[]);
    keepOriginal = _sp?.getBool(_kKeepOriginal) ?? true;
    showFavoritesTab = _sp?.getBool(_kShowFavTab) ?? true;
    notifyListeners();
  }

  bool has(String id) => basket.contains(id);

  void addToBasket(String id) {
    if (basket.contains(id)) return;
    basket.add(id);
    _saveBasket();
    notifyListeners();
  }

  void removeFromBasket(String id) {
    basket.remove(id);
    _saveBasket();
    notifyListeners();
  }

  void clearBasket() {
    basket.clear();
    _saveBasket();
    notifyListeners();
  }

  bool isFavorite(String id) => favorites.contains(id);

  void setFavorite(String id, bool value) {
    if (value) {
      favorites.add(id);
    } else {
      favorites.remove(id);
    }
    _sp?.setStringList(_kFav, favorites.toList());
    notifyListeners();
  }

  void setKeepOriginal(bool value) {
    keepOriginal = value;
    _sp?.setBool(_kKeepOriginal, value);
    notifyListeners();
  }

  void setShowFavoritesTab(bool value) {
    showFavoritesTab = value;
    _sp?.setBool(_kShowFavTab, value);
    notifyListeners();
  }

  void _saveBasket() => _sp?.setStringList(_kBasket, basket);
}
