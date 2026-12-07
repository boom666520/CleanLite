import 'package:flutter/material.dart';

import '../media.dart';
import '../photo_service.dart';
import '../store.dart';
import '../widgets.dart';
import 'viewer_page.dart';

/// 收藏：整理时下滑收藏的都在这里，点开能看大图、缩放、裁剪。
class FavoritesPage extends StatefulWidget {
  const FavoritesPage({super.key});

  @override
  State<FavoritesPage> createState() => _FavoritesPageState();
}

class _FavoritesPageState extends State<FavoritesPage> {
  List<MediaItem> _items = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _refresh();
    Store.instance.addListener(_onStoreChange);
  }

  @override
  void dispose() {
    Store.instance.removeListener(_onStoreChange);
    super.dispose();
  }

  List<String> _lastIds = const [];

  void _onStoreChange() {
    if (!mounted) return;
    final ids = Store.instance.favorites.toList();
    if (ids.length == _lastIds.length &&
        ids.every((e) => _lastIds.contains(e))) {
      return;
    }
    _refresh();
  }

  Future<void> _refresh() async {
    final ids = Store.instance.favorites.toList();
    _lastIds = ids;
    if (ids.isEmpty) {
      if (!mounted) return;
      setState(() {
        _items = const [];
        _loading = false;
      });
      return;
    }
    final items = await PhotoService.itemsByIds(ids);
    if (!mounted) return;
    setState(() {
      _items = items;
      _loading = false;
    });
  }

  Future<void> _unfavorite(MediaItem item) async {
    Store.instance.setFavorite(item.id, false);
    await PhotoService.setFavorite(item.id, false);
  }

  @override
  Widget build(BuildContext context) {
    final count = Store.instance.favorites.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        surfaceTintColor: Colors.transparent,
        title: Text(count == 0 ? '收藏' : '收藏 $count'),
        actions: [
          IconButton(
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _items.isEmpty
              ? _empty()
              : GridView.builder(
                  padding: const EdgeInsets.all(3),
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 3,
                    mainAxisSpacing: 3,
                    crossAxisSpacing: 3,
                  ),
                  itemCount: _items.length,
                  itemBuilder: (context, i) {
                    final item = _items[i];
                    return GestureDetector(
                      onTap: () {
                        Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => ViewerPage(item: item),
                        ));
                      },
                      onLongPress: () => _confirmUnfavorite(item),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: AssetThumb(
                                asset: item.asset, pxW: 320, pxH: 320),
                          ),
                          if (item.kind == MediaKind.video)
                            const Center(
                              child: IgnorePointer(
                                child: Icon(Icons.play_circle_fill,
                                    size: 26, color: Colors.white70),
                              ),
                            ),
                          const Positioned(
                            right: 4,
                            bottom: 4,
                            child: IgnorePointer(
                              child: Icon(Icons.favorite,
                                  size: 14, color: Colors.white),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.heart_broken, size: 46, color: Colors.black26),
          SizedBox(height: 12),
          Text('还没有收藏',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          SizedBox(height: 6),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 40),
            child: Text(
              '整理时下滑卡片就收藏了，也会同步到系统相册的收藏夹',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmUnfavorite(MediaItem item) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        content: const Text('取消收藏这张？照片本身不会被删除。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('取消收藏'),
          ),
        ],
      ),
    );
    if (ok == true) await _unfavorite(item);
  }
}
