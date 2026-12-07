import 'package:flutter/material.dart';

import '../media.dart';
import '../photo_service.dart';
import '../store.dart';
import '../widgets.dart';
import 'viewer_page.dart';

class BasketPage extends StatefulWidget {
  const BasketPage({super.key});

  @override
  State<BasketPage> createState() => _BasketPageState();
}

class _BasketPageState extends State<BasketPage> {
  List<MediaItem> _items = const [];
  bool _deleting = false;

  @override
  void initState() {
    super.initState();
    _refresh();
    Store.instance.addListener(_refresh);
  }

  @override
  void dispose() {
    Store.instance.removeListener(_refresh);
    super.dispose();
  }

  Future<void> _refresh() async {
    final items = await PhotoService.itemsByIds(Store.instance.basket);
    if (!mounted) return;
    setState(() => _items = items);
  }

  @override
  Widget build(BuildContext context) {
    final count = Store.instance.basket.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        surfaceTintColor: Colors.transparent,
        title: const Text('待删篮'),
        actions: [
          if (count > 0)
            TextButton(
              onPressed: _deleting
                  ? null
                  : () {
                      Store.instance.clearBasket();
                      setState(() => _items = const []);
                    },
              child: const Text('清空'),
            ),
        ],
      ),
      body: count == 0 ? _empty() : _grid(count),
    );
  }

  Widget _empty() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: const [
          Icon(Icons.delete_outline, size: 46, color: Colors.black26),
          SizedBox(height: 12),
          Text('还没有标记要删的',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600)),
          SizedBox(height: 6),
          Text('去「整理」里上滑标记，回来这里统一删除',
              style: TextStyle(fontSize: 12, color: Colors.black45)),
        ],
      ),
    );
  }

  Widget _grid(int count) {
    return Column(
      children: [
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.all(3),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 3,
              crossAxisSpacing: 3,
            ),
            itemCount: _items.length,
            itemBuilder: (context, i) {
              final item = _items[i];
              return Stack(
                fit: StackFit.expand,
                children: [
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ViewerPage(item: item),
                      ));
                    },
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child:
                          AssetThumb(asset: item.asset, pxW: 320, pxH: 320),
                    ),
                  ),
                  if (item.kind == MediaKind.video)
                    const Center(
                      child: IgnorePointer(
                        child: Icon(Icons.play_circle_fill,
                            size: 26, color: Colors.white70),
                      ),
                    ),
                  Positioned(
                    right: 2,
                    top: 2,
                    child: GestureDetector(
                      onTap: () {
                        Store.instance.removeFromBasket(item.id);
                        setState(() {
                          _items = List.of(_items)..removeWhere((e) => e.id == item.id);
                        });
                      },
                      child: Container(
                        decoration: const BoxDecoration(
                          color: Color(0x88000000),
                          shape: BoxShape.circle,
                        ),
                        padding: const EdgeInsets.all(2),
                        child: const Icon(Icons.close,
                            size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
        Container(
          padding: EdgeInsets.fromLTRB(
              16, 10, 16, MediaQuery.of(context).padding.bottom + 10),
          color: Colors.white,
          child: Row(
            children: [
              Text('共 $count 项', style: const TextStyle(fontSize: 14)),
              const Spacer(),
              GestureDetector(
                onTap: _deleting ? null : _confirmDelete,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: _deleting
                        ? Colors.black12
                        : const Color(0xFFFF453A),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: _deleting
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white),
                        )
                      : const Text('删除这些',
                          style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _confirmDelete() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('删除这 ${Store.instance.basket.length} 项？'),
        content: const Text('删掉的会进系统「最近删除」，30 天内可恢复。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('删除',
                style: TextStyle(color: Color(0xFFFF453A))),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _deleting = true);
    var message = '已删除，可在系统「最近删除」里恢复';
    try {
      await PhotoService.delete(List.of(Store.instance.basket));
      Store.instance.clearBasket();
      if (mounted) setState(() => _items = const []);
    } catch (e) {
      message = '删除失败：$e';
    }
    if (!mounted) return;
    setState(() => _deleting = false);
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }
}
