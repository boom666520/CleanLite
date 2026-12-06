import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 全局状态：待删篮 + 收藏清单，都落在本地 SharedPreferences。
class Store extends ChangeNotifier {
  Store._();
  static final Store instance = Store._();

  static const _kBasket = 'cleanlite.pending.delete';
  static const _kFav = 'cleanlite.favorites';

  final List<String> basket = <String>[];
  final Set<String> favorites = <String>{};

  SharedPreferences? _sp;

  Future<void> init() async {
    _sp = await SharedPreferences.getInstance();
    basket
      ..clear()
      ..addAll(_sp?.getStringList(_kBasket) ?? const <String>[]);
    favorites
      ..clear()
      ..addAll(_sp?.getStringList(_kFav) ?? const <String>[]);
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

  void _saveBasket() => _sp?.setStringList(_kBasket, basket);
}
