import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:photo_manager/photo_manager.dart';

import 'media.dart';

IconData kindIcon(MediaKind kind) {
  switch (kind) {
    case MediaKind.photo:
      return Icons.photo;
    case MediaKind.video:
      return Icons.play_circle_fill;
    case MediaKind.live:
      return Icons.motion_photos_on;
    case MediaKind.gif:
      return Icons.gif_box;
  }
}

/// 相册缩略图，带一层内存缓存，来回划不会重复解码。
class AssetThumb extends StatefulWidget {
  final AssetEntity asset;
  final int pxW;
  final int pxH;
  final BoxFit fit;

  const AssetThumb({
    super.key,
    required this.asset,
    this.pxW = 320,
    this.pxH = 320,
    this.fit = BoxFit.cover,
  });

  @override
  State<AssetThumb> createState() => _AssetThumbState();
}

class _AssetThumbState extends State<AssetThumb> {
  static final Map<String, Uint8List> _cache = {};

  Uint8List? _data;

  String get _key => '${widget.asset.id}_${widget.pxW}x${widget.pxH}';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant AssetThumb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.asset.id != widget.asset.id) {
      _data = null;
      _load();
    }
  }

  Future<void> _load() async {
    final hit = _cache[_key];
    if (hit != null) {
      if (mounted) setState(() => _data = hit);
      return;
    }
    try {
      final data = await widget.asset.thumbnailDataWithSize(
        ThumbnailSize(widget.pxW, widget.pxH),
        quality: 92,
      );
      if (data == null) return;
      if (_cache.length > 120) _cache.clear();
      _cache[_key] = data;
      if (mounted) setState(() => _data = data);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final data = _data;
    if (data == null) {
      return const ColoredBox(color: Color(0xFF1C1C1E));
    }
    return Image.memory(
      data,
      fit: widget.fit,
      gaplessPlayback: true,
      filterQuality: FilterQuality.medium,
    );
  }
}

/// 首页入口卡片
class EntryCard extends StatelessWidget {
  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;

  const EntryCard({
    super.key,
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [tint.withOpacity(0.85), tint],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: Colors.white, size: 21),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 18, color: Colors.black26),
        ],
      ),
    );
  }
}
