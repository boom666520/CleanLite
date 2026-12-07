import 'package:flutter/material.dart';

import '../store.dart';
import 'basket_page.dart';
import 'favorites_page.dart';
import 'home_page.dart';
import 'search_page.dart';

/// 底部四个入口：整理 / 待删 / 收藏 / 搜索。
class RootPage extends StatefulWidget {
  const RootPage({super.key});

  @override
  State<RootPage> createState() => _RootPageState();
}

class _RootPageState extends State<RootPage> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pending = Store.instance.basket.length;
    final showFav = Store.instance.showFavoritesTab;
    final pages = <Widget>[
      const HomePage(),
      const BasketPage(),
      if (showFav) const FavoritesPage(),
      const SearchPage(),
    ];
    final index = _index.clamp(0, pages.length - 1);

    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        return Scaffold(
          body: IndexedStack(
            index: index,
            children: pages,
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.view_stream_outlined),
                selectedIcon: Icon(Icons.view_stream),
                label: '整理',
              ),
              NavigationDestination(
                icon: Badge.count(
                  count: pending,
                  isLabelVisible: pending > 0,
                  child: const Icon(Icons.delete_outline),
                ),
                selectedIcon: Badge.count(
                  count: pending,
                  isLabelVisible: pending > 0,
                  child: const Icon(Icons.delete),
                ),
                label: '待删',
              ),
              if (showFav)
                const NavigationDestination(
                  icon: Icon(Icons.favorite_border),
                  selectedIcon: Icon(Icons.favorite),
                  label: '收藏',
                ),
              const NavigationDestination(
                icon: Icon(Icons.search),
                label: '搜索',
              ),
            ],
          ),
        );
      },
    );
  }
}
