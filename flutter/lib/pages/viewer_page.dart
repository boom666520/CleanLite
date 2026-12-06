import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';
import 'package:video_player/video_player.dart';

import '../media.dart';
import '../motion.dart';
import 'crop_page.dart';

/// 全屏看图：双指放大、双击缩放、裁剪；视频和动态照片直接播放。
class ViewerPage extends StatefulWidget {
  final MediaItem item;

  const ViewerPage({super.key, required this.item});

  @override
  State<ViewerPage> createState() => _ViewerPageState();
}

class _ViewerPageState extends State<ViewerPage> {
  final TransformationController _zoom = TransformationController();

  Uint8List? _bytes;
  bool _loadingImage = true;

  VideoPlayerController? _video;
  bool _videoReady = false;
  bool _isMotion = false;

  @override
  void initState() {
    super.initState();
    _boot();
  }

  @override
  void dispose() {
    _video?.dispose();
    _zoom.dispose();
    super.dispose();
  }

  Future<void> _boot() async {
    final item = widget.item;

    if (item.kind == MediaKind.video) {
      final file = await item.asset.file;
      if (file != null) {
        await _playFile(file, autoplay: true);
      }
      if (mounted) setState(() => _loadingImage = false);
      return;
    }

    // 图片：优先拿原图，拿不到退到 2048 的缩略图
    try {
      Uint8List? data;
      final file = await item.asset.originFile;
      if (file != null) {
        data = await file.readAsBytes();
      }
      data ??= await item.asset.thumbnailDataWithSize(
        const ThumbnailSize(2048, 2048),
        quality: 100,
      );
      if (mounted) {
        setState(() {
          _bytes = data;
          _loadingImage = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingImage = false);
    }

    final motion = await MotionPhoto.has(item.asset);
    if (mounted) {
      setState(() => _isMotion = motion);
    }
  }

  Future<void> _playFile(File file, {bool autoplay = true}) async {
    final old = _video;
    final controller = VideoPlayerController.file(file);
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (autoplay) await controller.play();
    } catch (_) {
      await controller.dispose();
      return;
    }
    await old?.dispose();
    if (!mounted) {
      await controller.dispose();
      return;
    }
    setState(() {
      _video = controller;
      _videoReady = true;
    });
  }

  Future<void> _playMotion() async {
    final file = await MotionPhoto.extract(widget.item.asset);
    if (file == null) {
      _toast('这张图里没有可播放的动态部分');
      return;
    }
    await _playFile(file);
  }

  void _togglePlay() {
    final v = _video;
    if (v == null) return;
    setState(() {
      if (v.value.isPlaying) {
        v.pause();
      } else {
        v.play();
      }
    });
  }

  void _toggleZoom(TapDownDetails details) {
    if (_zoom.value == Matrix4.identity()) {
      final position = details.localPosition;
      _zoom.value = Matrix4.identity()
        ..translate(-position.dx, -position.dy)
        ..scale(2.6)
        ..translate(position.dx / 2.6, position.dy / 2.6);
    } else {
      _zoom.value = Matrix4.identity();
    }
  }

  Future<void> _crop() async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => CropPage(asset: widget.item.asset)),
    );
    if (saved == true && mounted) {
      _toast('已保存裁剪后的照片到相册');
    }
  }

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          children: [
            Positioned.fill(child: _content()),
            Positioned(left: 0, right: 0, top: 0, child: _topBar()),
            if (_videoReady && _video != null)
              Positioned(left: 0, right: 0, bottom: 0, child: _videoBar()),
          ],
        ),
      ),
    );
  }

  Widget _content() {
    if (_videoReady && _video != null) {
      final v = _video!;
      return Center(
        child: AspectRatio(
          aspectRatio: v.value.aspectRatio == 0 ? 16 / 9 : v.value.aspectRatio,
          child: VideoPlayer(v),
        ),
      );
    }

    if (_loadingImage) {
      return const Center(child: CircularProgressIndicator(color: Colors.white));
    }

    final bytes = _bytes;
    if (bytes == null) {
      return const Center(
        child: Text('这张照片暂时读不出来',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
      );
    }

    return GestureDetector(
      onDoubleTapDown: _toggleZoom,
      onDoubleTap: () {},
      child: InteractiveViewer(
        transformationController: _zoom,
        minScale: 1,
        maxScale: 5,
        child: Center(
          child: Image.memory(
            bytes,
            fit: BoxFit.contain,
            gaplessPlayback: true,
          ),
        ),
      ),
    );
  }

  Widget _topBar() {
    final isImage = widget.item.kind != MediaKind.video;
    return Container(
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 4,
        left: 8,
        right: 8,
        bottom: 10,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xA6000000), Color(0x00000000)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
          const Spacer(),
          if (_videoReady && _video != null)
            IconButton(
              onPressed: _togglePlay,
              icon: Icon(
                _video!.value.isPlaying ? Icons.pause : Icons.play_arrow,
                color: Colors.white,
              ),
            ),
          if (_isMotion && _video == null)
            TextButton.icon(
              onPressed: _playMotion,
              icon: const Icon(Icons.motion_photos_on,
                  color: Colors.white, size: 18),
              label: const Text('播放实况',
                  style: TextStyle(color: Colors.white, fontSize: 13)),
            ),
          if (isImage && _video == null)
            IconButton(
              onPressed: _crop,
              tooltip: '裁剪',
              icon: const Icon(Icons.crop, color: Colors.white),
            ),
        ],
      ),
    );
  }

  Widget _videoBar() {
    final v = _video!;
    return Container(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 12,
        bottom: MediaQuery.of(context).padding.bottom + 10,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0x00000000), Color(0xA6000000)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: v,
        builder: (context, value, _) {
          final total = value.duration.inMilliseconds;
          final pos = value.position.inMilliseconds;
          return Row(
            children: [
              Text(_fmt(value.position),
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
              Expanded(
                child: Slider(
                  value: total == 0
                      ? 0
                      : (pos / total).clamp(0.0, 1.0).toDouble(),
                  activeColor: Colors.white,
                  inactiveColor: Colors.white24,
                  onChanged: (p) {
                    v.seekTo(Duration(
                        milliseconds: (total * p).round()));
                  },
                ),
              ),
              Text(_fmt(value.duration),
                  style: const TextStyle(color: Colors.white70, fontSize: 11)),
            ],
          );
        },
      ),
    );
  }

  String _fmt(Duration d) {
    final m = d.inMinutes;
    final s = d.inSeconds % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }
}
