import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';
import 'package:photo_manager/photo_manager.dart';

/// Android 的「动态照片」（Motion Photo / Live Photo）。
/// 它是一张 JPEG，尾部拼了一段 MP4。这里只在文件末尾 512KB 里找 ftyp 盒子，
/// 不整文件扫描，避免滑卡时卡顿。
class MotionPhoto {
  static Future<bool> has(AssetEntity asset) async {
    if (asset.type != AssetType.image) return false;
    RandomAccessFile? raf;
    try {
      final file = await asset.originFile;
      if (file == null) return false;

      raf = await file.open();
      final length = await raf.length();
      if (length < 200 * 1024) return false;

      final start = length > 524288 ? length - 524288 : 0;
      await raf.setPosition(start);
      final tail = await raf.read(length - start);
      return _findFtyp(tail) >= 0;
    } catch (_) {
      return false;
    } finally {
      await raf?.close();
    }
  }

  /// 把尾部的 MP4 抠出来写进临时目录，失败返回 null。
  static Future<File?> extract(AssetEntity asset) async {
    RandomAccessFile? raf;
    try {
      final file = await asset.originFile;
      if (file == null) return null;

      raf = await file.open();
      final length = await raf.length();
      final start = length > 524288 ? length - 524288 : 0;
      await raf.setPosition(start);
      final tail = await raf.read(length - start);

      final index = _findFtyp(tail);
      if (index < 4) return null;

      final videoStart = start + index - 4;
      await raf.setPosition(videoStart);
      final data = await raf.read(length - videoStart);
      if (data.length < 1024) return null;

      final dir = await getTemporaryDirectory();
      final out =
          File('${dir.path}/motion_${asset.id.replaceAll('/', '_')}.mp4');
      await out.writeAsBytes(data, flush: true);
      return out;
    } catch (_) {
      return null;
    } finally {
      await raf?.close();
    }
  }

  static int _findFtyp(Uint8List bytes) {
    const marker = [0x66, 0x74, 0x79, 0x70]; // ftyp
    for (int i = bytes.length - 4; i >= 0; i--) {
      if (bytes[i] == marker[0] &&
          bytes[i + 1] == marker[1] &&
          bytes[i + 2] == marker[2] &&
          bytes[i + 3] == marker[3]) {
        return i;
      }
    }
    return -1;
  }
}
