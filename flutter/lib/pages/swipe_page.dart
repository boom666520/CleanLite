import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../media.dart';
import '../photo_service.dart';
import '../motion.dart';
import '../store.dart';
import '../widgets.dart';
import 'basket_page.dart';
import 'viewer_page.dart';

enum _Action { delete, keep, favorite }

class SwipePage extends StatefulWidget {
  final String title;
  final List<MediaItem> items;

  const SwipePage({super.key, required this.title, required this.items});

  @override
  State<SwipePage> createState() => _SwipePageState();
}

class _SwipePageState extends State<SwipePage> {
  final Store _store = Store.instance;

  int _index = 0;
  int _deleted = 0;
  int _kept = 0;
  int _faved = 0;

  final List<String> _historyIds = [];
  final List<_Action> _historyActions = [];

  Offset _drag = Offset.zero;
  bool _animating = false;
  String? _albumStatus;

  int get _total => widget.items.length;
  bool get _finished => _total > 0 && _index >= _total;
  MediaItem? get _current => _index < _total ? widget.items[_index] : null;
  List<MediaItem> get _upcoming => widget.items.skip(_index).take(3).toList();
  double get _progress => _total == 0 ? 0 : _index / _total;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: _buildBody(context),
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (widget.items.isEmpty) {
      return const Center(
        child: Text('这里没有可整理的项目',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
      );
    }
    if (_finished) return _summary(context);

    return Stack(
      children: [
        _deck(context),
        Positioned(left: 0, right: 0, top: 0, child: _topBar(context)),
        Positioned(left: 0, right: 0, bottom: 0, child: _bottomBar(context)),
      ],
    );
  }

  // MARK: 顶部

  Widget _topBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 6,
        left: 12,
        right: 12,
        bottom: 12,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xA6000000), Color(0x00000000)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _iconButton(Icons.chevron_left, () => Navigator.of(context).pop()),
              Expanded(
                child: Column(
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${_index + 1} / $_total',
                      style: const TextStyle(
                        color: Colors.white60,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              _iconButton(
                Icons.undo,
                _historyIds.isEmpty ? null : _undo,
                dim: _historyIds.isEmpty,
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(2),
            child: LinearProgressIndicator(
              value: _progress,
              minHeight: 3,
              backgroundColor: Colors.white24,
              valueColor: const AlwaysStoppedAnimation<Color>(Colors.white),
            ),
          ),
        ],
      ),
    );
  }

  Widget _iconButton(IconData icon, VoidCallback? onTap, {bool dim = false}) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 36,
        height: 36,
        child: Icon(
          icon,
          color: dim ? Colors.white30 : Colors.white,
          size: 22,
        ),
      ),
    );
  }

  // MARK: 底部

  Widget _bottomBar(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        bottom: MediaQuery.of(context).padding.bottom + 8,
        top: 10,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0x00000000), Color(0x99000000)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(30),
            child: BackdropFilter(
              filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.10),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: Colors.white.withOpacity(0.12)),
                ),
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Row(
                  children: [
                    _barButton('待删', Icons.delete, const Color(0xFFFF453A),
                        () => _commit(_Action.delete)),
                    _barDivider(),
                    _barButton('保留', Icons.visibility, const Color(0xFF30D158),
                        () => _commit(_Action.keep)),
                    _barDivider(),
                    _barButton('收藏', Icons.favorite, const Color(0xFFFFD60A),
                        () => _commit(_Action.favorite)),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '上滑待删 · 右滑保留 · 下滑收藏',
            style: TextStyle(color: Colors.white38, fontSize: 11),
          ),
        ],
      ),
    );
  }

  Widget _barDivider() => Container(
        width: 1,
        height: 28,
        color: Colors.white.withOpacity(0.12),
      );

  Widget _barButton(
      String label, IconData icon, Color tint, VoidCallback onTap) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, color: tint, size: 20),
              const SizedBox(height: 4),
              Text(label,
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          ),
        ),
      ),
    );
  }

  // MARK: 卡片堆

  Widget _deck(BuildContext context) {
    final list = _upcoming;
    final children = <Widget>[];

    for (int i = list.length - 1; i >= 0; i--) {
      final isTop = i == 0;
      Widget card = _SwipeCard(item: list[i]);

      if (!isTop) {
        card = Transform.translate(
          offset: Offset(0, i * 10.0),
          child: Transform.scale(scale: 1 - i * 0.04, child: card),
        );
        if (i >= 2) card = Opacity(opacity: 0.6, child: card);
      } else {
        card = AnimatedContainer(
          duration:
              _animating ? const Duration(milliseconds: 190) : Duration.zero,
          curve: Curves.easeOut,
          transform: Matrix4.identity()
            ..translate(_drag.dx, _drag.dy)
            ..rotateZ(_drag.dx / 900),
          child: card,
        );
      }

      children.add(IgnorePointer(ignoring: !isTop, child: card));
    }

    children.add(_hint());

    return Positioned.fill(
      child: Padding(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 96,
          bottom: MediaQuery.of(context).padding.bottom + 128,
          left: 10,
          right: 10,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanUpdate: (details) {
            if (_animating) return;
            setState(() => _drag += details.delta);
          },
          onPanEnd: (_) => _settle(),
          child: Stack(fit: StackFit.expand, children: children),
        ),
      ),
    );
  }

  Widget _hint() {
    if (_drag.dy < -60) return _hintLabel('待删', const Color(0xFFFF453A));
    if (_drag.dy > 60) return _hintLabel('收藏', const Color(0xFFFFD60A));
    if (_drag.dx > 60) return _hintLabel('保留', const Color(0xFF30D158));
    return const SizedBox.shrink();
  }

  Widget _hintLabel(String text, Color color) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.black.withOpacity(0.5),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: color.withOpacity(0.8), width: 1.5),
        ),
        child: Text(
          text,
          style: TextStyle(
            color: color,
            fontSize: 22,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }

  // MARK: 手势结算

  void _settle() {
    if (_drag.dy < -120) {
      _commit(_Action.delete);
    } else if (_drag.dy > 120) {
      _commit(_Action.favorite);
    } else if (_drag.dx > 120) {
      _commit(_Action.keep);
    } else {
      setState(() => _drag = Offset.zero);
    }
  }

  void _commit(_Action action) {
    if (_animating) return;

    Offset target;
    switch (action) {
      case _Action.delete:
        target = const Offset(0, -900);
        break;
      case _Action.keep:
        target = const Offset(700, 0);
        break;
      case _Action.favorite:
        target = const Offset(0, 900);
        break;
    }

    setState(() {
      _animating = true;
      _drag = target;
    });

    Timer(const Duration(milliseconds: 190), () {
      if (!mounted) return;
      _apply(action);
      setState(() {
        _animating = false;
        _drag = Offset.zero;
      });
    });
  }

  void _apply(_Action action) {
    final item = _current;
    if (item == null) return;

    _historyIds.add(item.id);
    _historyActions.add(action);

    switch (action) {
      case _Action.delete:
        _deleted++;
        _store.addToBasket(item.id);
        break;
      case _Action.keep:
        _kept++;
        break;
      case _Action.favorite:
        _faved++;
        _store.setFavorite(item.id, true);
        PhotoService.setFavorite(item.id, true);
        break;
    }

    _index++;
  }

  void _undo() {
    if (_historyIds.isEmpty) return;
    final id = _historyIds.removeLast();
    final action = _historyActions.removeLast();

    switch (action) {
      case _Action.delete:
        _deleted = _deleted > 0 ? _deleted - 1 : 0;
        _store.removeFromBasket(id);
        break;
      case _Action.keep:
        _kept = _kept > 0 ? _kept - 1 : 0;
        break;
      case _Action.favorite:
        _faved = _faved > 0 ? _faved - 1 : 0;
        _store.setFavorite(id, false);
        break;
    }

    setState(() => _index = _index > 0 ? _index - 1 : 0);
  }

  // MARK: 结算页

  Widget _summary(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.check_circle, color: Color(0xFF30D158), size: 52),
            const SizedBox(height: 18),
            const Text('这一轮处理完了',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                _stat(_deleted, '待删', const Color(0xFFFF453A)),
                const SizedBox(width: 34),
                _stat(_kept, '保留', const Color(0xFF30D158)),
                const SizedBox(width: 34),
                _stat(_faved, '收藏', const Color(0xFFFFD60A)),
              ],
            ),
            const SizedBox(height: 30),
            _primaryButton(
              '去待删篮确认删除',
              enabled: _deleted > 0,
              filled: true,
              onTap: () {
                Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => const BasketPage(),
                ));
              },
            ),
            const SizedBox(height: 10),
            _primaryButton(
              '把收藏的 $_faved 张加入相册',
              enabled: _faved > 0,
              filled: false,
              onTap: () => _askAlbumName(context),
            ),
            if (_albumStatus != null) ...[
              const SizedBox(height: 10),
              Text(_albumStatus!,
                  style: const TextStyle(color: Colors.white60, fontSize: 12)),
            ],
            const SizedBox(height: 6),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: const Text('返回',
                  style: TextStyle(color: Colors.white70, fontSize: 14)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stat(int value, String label, Color color) {
    return Column(
      children: [
        Text('$value',
            style: TextStyle(
                color: color, fontSize: 22, fontWeight: FontWeight.bold)),
        const SizedBox(height: 4),
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
      ],
    );
  }

  Widget _primaryButton(
    String text, {
    required bool enabled,
    required bool filled,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      width: double.infinity,
      child: GestureDetector(
        onTap: enabled ? onTap : null,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 14),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: filled
                ? (enabled
                    ? const Color(0xFF0A84FF)
                    : Colors.white.withOpacity(0.15))
                : Colors.white.withOpacity(0.10),
            borderRadius: BorderRadius.circular(14),
          ),
          child: Text(
            text,
            style: TextStyle(
              color: filled
                  ? Colors.white
                  : (enabled ? const Color(0xFF0A84FF) : Colors.white38),
              fontSize: 15,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _askAlbumName(BuildContext context) async {
    final controller = TextEditingController(text: '精选');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('加入相册'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(hintText: '相册名称'),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, controller.text.trim()),
            child: const Text('确定'),
          ),
        ],
      ),
    );
    if (name == null) return;

    final title = name.isEmpty ? '精选' : name;
    final ids = _store.favorites.toList();
    try {
      final added = await PhotoService.addToAlbum(ids, title);
      setState(() {
        _albumStatus = added < 0
            ? '系统里还没有叫「$title」的相册，先在相册 App 里建一个同名的'
            : '已把 $added 张加入相册「$title」';
      });
    } catch (e) {
      setState(() => _albumStatus = '加入失败：$e');
    }
  }
}

// MARK: - 单张卡片

class _SwipeCard extends StatefulWidget {
  final MediaItem item;

  const _SwipeCard({required this.item});

  @override
  State<_SwipeCard> createState() => _SwipeCardState();
}

class _SwipeCardState extends State<_SwipeCard> {
  bool _motion = false;

  @override
  void initState() {
    super.initState();
    _detect();
  }

  Future<void> _detect() async {
    if (widget.item.kind == MediaKind.video) return;
    final motion = await MotionPhoto.has(widget.item.asset);
    if (mounted && motion) setState(() => _motion = true);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final size = MediaQuery.of(context).size;
    final ratio = MediaQuery.of(context).devicePixelRatio;
    final pxW = (size.width * ratio).clamp(720, 1440).toInt();
    final pxH = (size.height * ratio).clamp(1200, 2600).toInt();

    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ViewerPage(item: item),
        ));
      },
      child: Container(
        decoration: BoxDecoration(
          color: const Color(0xFF1C1C1E),
          borderRadius: BorderRadius.circular(16),
          boxShadow: const [
            BoxShadow(
                color: Color(0x66000000),
                blurRadius: 12,
                offset: Offset(0, 8)),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            AssetThumb(asset: item.asset, pxW: pxW, pxH: pxH),
            if (item.kind == MediaKind.video)
              const Center(
                child: Icon(Icons.play_circle_fill,
                    size: 54, color: Colors.white70),
              ),
            Positioned(left: 12, top: 12, child: _kindBadge(item)),
            Positioned(right: 12, top: 12, child: _expandBadge()),
            Positioned(left: 12, bottom: 12, child: _dateBadge(item)),
          ],
        ),
      ),
    );
  }

  Widget _expandBadge() {
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.35),
        shape: BoxShape.circle,
      ),
      child: const Icon(Icons.zoom_out_map, size: 14, color: Colors.white),
    );
  }

  Widget _kindBadge(MediaItem item) {
    final label = _motion && item.kind == MediaKind.photo
        ? MediaKind.live.label
        : item.kind.label;
    final icon = _motion && item.kind == MediaKind.photo
        ? kindIcon(MediaKind.live)
        : kindIcon(item.kind);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.45),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 11, color: Colors.white),
          const SizedBox(width: 4),
          Text(label,
              style: const TextStyle(color: Colors.white, fontSize: 10)),
        ],
      ),
    );
  }

  Widget _dateBadge(MediaItem item) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.42),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (Store.instance.isFavorite(item.id)) ...[
            const Icon(Icons.star, size: 10, color: Color(0xFFFFD60A)),
            const SizedBox(width: 4),
          ],
          Text(item.dateText,
              style: const TextStyle(color: Colors.white, fontSize: 11)),
          if (item.kind == MediaKind.video && item.durationText.isNotEmpty) ...[
            const SizedBox(width: 6),
            Text(item.durationText,
                style: const TextStyle(color: Colors.white70, fontSize: 11)),
          ],
        ],
      ),
    );
  }
}
