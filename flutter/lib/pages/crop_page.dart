import 'dart:io' as io;
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:photo_manager/photo_manager.dart';

import '../photo_service.dart';
import '../store.dart';

/// 简单裁剪：拖四个角缩放，按住中间移动，保存成一张新照片，原图不动。
class CropPage extends StatefulWidget {
  final AssetEntity asset;

  const CropPage({super.key, required this.asset});

  @override
  State<CropPage> createState() => _CropPageState();
}

enum _Handle { none, topLeft, topRight, bottomLeft, bottomRight, move }

class _CropPageState extends State<CropPage> {
  Uint8List? _bytes;
  ui.Image? _image;
  bool _loading = true;

  Rect? _display; // 图片在屏幕上的绘制区域
  Rect? _crop;
  _Handle _active = _Handle.none;
  Offset _startPoint = Offset.zero;
  Rect _startCrop = Rect.zero;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      Uint8List? data;
      final file = await widget.asset.originFile;
      if (file is io.File) {
        data = await file.readAsBytes();
      }
      data ??= await widget.asset.thumbnailDataWithSize(
        const ThumbnailSize(2400, 2400),
        quality: 100,
      );
      if (data == null) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final codec = await ui.instantiateImageCodec(data);
      final frame = await codec.getNextFrame();
      if (!mounted) return;
      setState(() {
        _bytes = data;
        _image = frame.image;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          child: Column(
            children: [
              _bar(),
              Expanded(child: _canvas()),
              _bottom(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(false),
            icon: const Icon(Icons.close, color: Colors.white),
          ),
          const Spacer(),
          const Text('裁剪', style: TextStyle(color: Colors.white, fontSize: 15)),
          const Spacer(),
          const SizedBox(width: 48),
        ],
      ),
    );
  }

  Widget _canvas() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: Colors.white));
    }
    final image = _image;
    final bytes = _bytes;
    if (image == null || bytes == null) {
      return const Center(
        child: Text('读不出这张照片',
            style: TextStyle(color: Colors.white54, fontSize: 13)),
      );
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final imgW = image.width.toDouble();
        final imgH = image.height.toDouble();
        final scale =
            math.min(constraints.maxWidth / imgW, constraints.maxHeight / imgH);
        final dispW = imgW * scale;
        final dispH = imgH * scale;
        final display = Rect.fromLTWH(
          (constraints.maxWidth - dispW) / 2,
          (constraints.maxHeight - dispH) / 2,
          dispW,
          dispH,
        );

        if (_display != display) {
          _display = display;
          _crop ??= display.deflate(math.min(dispW, dispH) * 0.08);
        }

        final crop = _crop ?? display;

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanStart: (d) => _onStart(d.localPosition, crop),
          onPanUpdate: _onUpdate,
          onPanEnd: (_) => _active = _Handle.none,
          child: Stack(
            children: [
              Positioned.fill(
                child: Image.memory(bytes, fit: BoxFit.contain),
              ),
              Positioned.fill(
                child: CustomPaint(
                  painter: _CropPainter(display: display, crop: crop),
                ),
              ),
              _handle(crop.topLeft - const Offset(16, 16)),
              _handle(
                  crop.topRight - const Offset(16, 16) + const Offset(32, 0)),
              _handle(
                  crop.bottomLeft - const Offset(16, 16) + const Offset(0, 32)),
              _handle(crop.bottomRight -
                  const Offset(16, 16) +
                  const Offset(32, 32)),
            ],
          ),
        );
      },
    );
  }

  Widget _handle(Offset topLeft) {
    return Positioned(
      left: topLeft.dx,
      top: topLeft.dy,
      child: Container(
        width: 32,
        height: 32,
        decoration: const BoxDecoration(
          color: Colors.transparent,
          shape: BoxShape.circle,
        ),
      ),
    );
  }

  void _onStart(Offset point, Rect crop) {
    const touch = 44.0;
    _startPoint = point;
    _startCrop = crop;

    if ((point - crop.topLeft).distance < touch) {
      _active = _Handle.topLeft;
    } else if ((point - crop.topRight).distance < touch) {
      _active = _Handle.topRight;
    } else if ((point - crop.bottomLeft).distance < touch) {
      _active = _Handle.bottomLeft;
    } else if ((point - crop.bottomRight).distance < touch) {
      _active = _Handle.bottomRight;
    } else if (crop.contains(point)) {
      _active = _Handle.move;
    } else {
      _active = _Handle.none;
    }
  }

  void _onUpdate(DragUpdateDetails details) {
    final display = _display;
    if (display == null || _crop == null) return;
    if (_active == _Handle.none) return;

    const minSize = 60.0;
    final delta = details.localPosition - _startPoint;
    var c = _startCrop;

    switch (_active) {
      case _Handle.topLeft:
        c = Rect.fromLTRB(
          (c.left + delta.dx).clamp(display.left, c.right - minSize),
          (c.top + delta.dy).clamp(display.top, c.bottom - minSize),
          c.right,
          c.bottom,
        );
        break;
      case _Handle.topRight:
        c = Rect.fromLTRB(
          c.left,
          (c.top + delta.dy).clamp(display.top, c.bottom - minSize),
          (c.right + delta.dx).clamp(c.left + minSize, display.right),
          c.bottom,
        );
        break;
      case _Handle.bottomLeft:
        c = Rect.fromLTRB(
          (c.left + delta.dx).clamp(display.left, c.right - minSize),
          c.top,
          c.right,
          (c.bottom + delta.dy).clamp(c.top + minSize, display.bottom),
        );
        break;
      case _Handle.bottomRight:
        c = Rect.fromLTRB(
          c.left,
          c.top,
          (c.right + delta.dx).clamp(c.left + minSize, display.right),
          (c.bottom + delta.dy).clamp(c.top + minSize, display.bottom),
        );
        break;
      case _Handle.move:
        final dx = delta.dx.clamp(
            display.left - _startCrop.left, display.right - _startCrop.right);
        final dy = delta.dy.clamp(
            display.top - _startCrop.top, display.bottom - _startCrop.bottom);
        c = _startCrop.shift(Offset(dx, dy));
        break;
      case _Handle.none:
        break;
    }

    setState(() => _crop = c);
  }

  Widget _bottom() {
    final keep = Store.instance.keepOriginal;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('保留原照片',
                  style: TextStyle(color: Colors.white70, fontSize: 13)),
              Switch(
                value: keep,
                onChanged: _saving
                    ? null
                    : (v) => setState(() => Store.instance.setKeepOriginal(v)),
              ),
            ],
          ),
          Text(
            keep ? '存成新的一张，原图不动' : '存成新的一张，存完删掉原图',
            style: const TextStyle(color: Colors.white38, fontSize: 11),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(false),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Text('取消',
                        style: TextStyle(color: Colors.white, fontSize: 15)),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: GestureDetector(
                  onTap: _saving ? null : _save,
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0A84FF),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Text('保存为新照片',
                            style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.w600)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _save() async {
    final image = _image;
    final display = _display;
    final crop = _crop;
    if (image == null || display == null || crop == null) return;

    setState(() => _saving = true);
    try {
      final scale = image.width / display.width;
      final src = Rect.fromLTWH(
        (crop.left - display.left) * scale,
        (crop.top - display.top) * scale,
        crop.width * scale,
        crop.height * scale,
      );

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      final dst = Rect.fromLTWH(0, 0, src.width, src.height);
      canvas.drawImageRect(image, src, dst, Paint());
      final picture = recorder.endRecording();
      final out = await picture.toImage(
        src.width.round().clamp(1, 6000),
        src.height.round().clamp(1, 6000),
      );
      final data = await out.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('编码失败');

      await PhotoManager.editor.saveImage(
        data.buffer.asUint8List(),
        filename: 'CleanLite_crop_${DateTime.now().millisecondsSinceEpoch}.png',
        relativePath: 'Pictures/CleanLite',
      );

      if (!Store.instance.keepOriginal) {
        try {
          await PhotoService.delete([widget.asset.id]);
        } catch (_) {}
      }

      if (!mounted) return;
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('保存失败：$e')));
    }
  }
}

class _CropPainter extends CustomPainter {
  final Rect display;
  final Rect crop;

  _CropPainter({required this.display, required this.crop});

  @override
  void paint(Canvas canvas, Size size) {
    final overlay = Path()..addRect(Offset.zero & size);
    final hole = Path()..addRect(crop);
    canvas.drawPath(
      Path.combine(PathOperation.difference, overlay, hole),
      Paint()..color = Colors.black.withOpacity(0.55),
    );

    final border = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5
      ..color = Colors.white;
    canvas.drawRect(crop, border);

    // 三分线
    final thin = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.8
      ..color = Colors.white.withOpacity(0.45);
    for (var i = 1; i < 3; i++) {
      final dx = crop.left + crop.width * i / 3;
      final dy = crop.top + crop.height * i / 3;
      canvas.drawLine(Offset(dx, crop.top), Offset(dx, crop.bottom), thin);
      canvas.drawLine(Offset(crop.left, dy), Offset(crop.right, dy), thin);
    }

    // 四角标记
    final corner = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..color = Colors.white;
    const len = 18.0;
    canvas.drawLine(crop.topLeft, crop.topLeft + const Offset(len, 0), corner);
    canvas.drawLine(crop.topLeft, crop.topLeft + const Offset(0, len), corner);
    canvas.drawLine(
        crop.topRight, crop.topRight - const Offset(len, 0), corner);
    canvas.drawLine(
        crop.topRight, crop.topRight + const Offset(0, len), corner);
    canvas.drawLine(
        crop.bottomLeft, crop.bottomLeft + const Offset(len, 0), corner);
    canvas.drawLine(
        crop.bottomLeft, crop.bottomLeft - const Offset(0, len), corner);
    canvas.drawLine(
        crop.bottomRight, crop.bottomRight - const Offset(len, 0), corner);
    canvas.drawLine(
        crop.bottomRight, crop.bottomRight - const Offset(0, len), corner);
  }

  @override
  bool shouldRepaint(covariant _CropPainter old) =>
      old.crop != crop || old.display != display;
}
