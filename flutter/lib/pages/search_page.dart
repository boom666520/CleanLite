import 'package:flutter/material.dart';

import '../media.dart';
import '../photo_service.dart';
import '../store.dart';
import '../widgets.dart';
import 'swipe_page.dart';
import 'viewer_page.dart';

enum _Filter { date, screenshot, video, gif, favorite }

class SearchPage extends StatefulWidget {
  const SearchPage({super.key});

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage> {
  final TextEditingController _controller = TextEditingController();

  _Filter _filter = _Filter.date;
  List<MediaItem> _results = const [];
  bool _working = false;
  bool _searched = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        surfaceTintColor: Colors.transparent,
        title: const Text('搜索'),
      ),
      body: Column(
        children: [
          _searchBar(),
          _filterBar(),
          const Divider(height: 1, color: Color(0x11000000)),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: Row(
        children: [
          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(11),
              ),
              child: TextField(
                controller: _controller,
                textInputAction: TextInputAction.search,
                onSubmitted: (_) => _run(),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: '输入年份或日期，如 2026、2026-05',
                  hintStyle: TextStyle(fontSize: 13, color: Colors.black38),
                  icon: Icon(Icons.search, size: 18, color: Colors.black38),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
              onPressed: _working ? null : _run, child: const Text('搜索')),
        ],
      ),
    );
  }

  Widget _filterBar() {
    const items = <_Filter, String>{
      _Filter.date: '日期',
      _Filter.screenshot: '截图',
      _Filter.video: '视频',
      _Filter.gif: 'GIF',
      _Filter.favorite: '收藏',
    };

    return SizedBox(
      height: 40,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        children: items.entries.map((entry) {
          final selected = _filter == entry.key;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () {
                setState(() => _filter = entry.key);
                _run();
              },
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: selected ? const Color(0xFF0A84FF) : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  entry.value,
                  style: TextStyle(
                    fontSize: 13,
                    color: selected ? Colors.white : Colors.black87,
                  ),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _body() {
    if (_working) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_results.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 40),
          child: Text(
            _searched ? '没有找到相关照片' : '上面的分类可以直接筛；\n输入年份（2026）或年月（2026-05）再点搜索。',
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 13, color: Colors.black45),
          ),
        ),
      );
    }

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
            itemCount: _results.length,
            itemBuilder: (context, i) {
              final item = _results[i];
              return GestureDetector(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ViewerPage(item: item),
                  ));
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(2),
                      child: AssetThumb(
                        asset: item.asset,
                        pxW: 320,
                        pxH: 320,
                      ),
                    ),
                    if (item.kind == MediaKind.video)
                      const Center(
                        child: Icon(Icons.play_circle_fill,
                            size: 26, color: Colors.white70),
                      ),
                  ],
                ),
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
              Text('${_results.length} 张',
                  style: const TextStyle(fontSize: 14)),
              const Spacer(),
              GestureDetector(
                onTap: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) =>
                        SwipePage(title: '搜索结果', items: List.of(_results)),
                  ));
                },
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0A84FF),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text('滑动整理',
                      style: TextStyle(
                          color: Colors.white, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _run() async {
    if (_working) return;
    setState(() {
      _working = true;
      _searched = true;
    });

    await PhotoService.ensurePermission();
    final keyword = _controller.text.trim();
    final filters = Store.instance.favorites;

    List<MediaItem> result = const [];

    try {
      if (_filter == _Filter.screenshot ||
          _filter == _Filter.video ||
          _filter == _Filter.gif ||
          _filter == _Filter.favorite) {
        final assets = await PhotoService.allAssets();
        final list = assets.map((a) => MediaItem(a)).where((item) {
          switch (_filter) {
            case _Filter.screenshot:
              return item.isScreenshot;
            case _Filter.video:
              return item.kind == MediaKind.video;
            case _Filter.gif:
              return item.kind == MediaKind.gif;
            case _Filter.favorite:
              return filters.contains(item.id);
            default:
              return false;
          }
        }).toList();
        result = list.take(600).toList();
      } else {
        if (keyword.isEmpty) {
          result = const [];
        } else {
          final assets = await PhotoService.allAssets();
          result = assets
              .map((a) => MediaItem(a))
              .where((item) {
                final d = item.date;
                final y = '${d.year}';
                final ym = '${d.year}-${d.month.toString().padLeft(2, '0')}';
                final ymd = '$ym-${d.day.toString().padLeft(2, '0')}';
                return y.contains(keyword) ||
                    ym.startsWith(keyword) ||
                    ymd.startsWith(keyword);
              })
              .take(600)
              .toList();
        }
      }
    } catch (_) {
      result = const [];
    }

    if (!mounted) return;
    setState(() {
      _results = result;
      _working = false;
    });
  }
}
