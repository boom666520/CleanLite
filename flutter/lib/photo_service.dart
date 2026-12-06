import 'dart:math';

import 'package:photo_manager/photo_manager.dart';

import 'media.dart';

/// 相册读写的唯一入口。所有操作都在本机，不走网络。
class PhotoService {
  static AssetPathEntity? _allAlbum;

  static Future<bool> ensurePermission() async {
    final state = await PhotoManager.requestPermissionExtend();
    return state.isAuth || state.hasAccess;
  }

  static Future<AssetPathEntity?> _albumAll() async {
    if (_allAlbum != null) return _allAlbum;
    final list = await PhotoManager.getAssetPathList(
      type: RequestType.common,
      onlyAll: true,
    );
    if (list.isEmpty) return null;
    _allAlbum = list.first;
    return _allAlbum;
  }

  static Future<List<AssetEntity>> allAssets() async {
    final album = await _albumAll();
    if (album == null) return const [];
    final total = await album.assetCountAsync;
    if (total <= 0) return const [];
    return album.getAssetListRange(start: 0, end: total);
  }

  static Future<List<MonthBucket>> monthBuckets() async {
    final assets = await allAssets();
    final counter = <String, int>{};
    final meta = <String, List<int>>{};

    for (final a in assets) {
      final d = a.createDateTime;
      final key = '${d.year}-${d.month}';
      counter[key] = (counter[key] ?? 0) + 1;
      meta[key] = [d.year, d.month];
    }

    final buckets = counter.entries.map((e) {
      final m = meta[e.key]!;
      return MonthBucket(m[0], m[1], e.value);
    }).toList();

    buckets.sort((a, b) {
      if (a.year != b.year) return b.year - a.year;
      return b.month - a.month;
    });
    return buckets;
  }

  static Future<List<MediaItem>> assetsInMonth(MonthBucket bucket) async {
    final assets = await allAssets();
    return assets
        .where((a) =>
            a.createDateTime.year == bucket.year &&
            a.createDateTime.month == bucket.month)
        .map((a) => MediaItem(a))
        .toList();
  }

  /// 先取总数再随机取不重复下标，不会把整库搬进内存
  static Future<List<MediaItem>> randomItems({int limit = 50}) async {
    final album = await _albumAll();
    if (album == null) return const [];
    final total = await album.assetCountAsync;
    if (total <= 0) return const [];

    final target = total < limit ? total : limit;
    final picked = <int>{};
    while (picked.length < target) {
      picked.add(_rand(total));
    }
    final sorted = picked.toList()..sort();
    final result = <MediaItem>[];
    for (final index in sorted) {
      final list = await album.getAssetListRange(start: index, end: index + 1);
      if (list.isNotEmpty) result.add(MediaItem(list.first));
    }
    return result;
  }

  static final _random = Random();

  static int _rand(int max) => _random.nextInt(max);

  static Future<List<MediaItem>> itemsByIds(List<String> ids) async {
    final list = <MediaItem>[];
    for (final id in ids) {
      final entity = await AssetEntity.fromId(id);
      if (entity != null) list.add(MediaItem(entity));
    }
    return list;
  }

  static Future<void> delete(List<String> ids) async {
    if (ids.isEmpty) return;
    await PhotoManager.editor.deleteWithIds(ids);
  }

  /// 加入相册，没有就新建。Android 上是复制进相册目录。
  static Future<int> addToAlbum(List<String> ids, String title) async {
    if (ids.isEmpty) return 0;

    AssetPathEntity? target = await _findAlbum(title);
    if (target == null) {
      target = await PhotoManager.editor.createAlbum(title);
    }
    if (target == null) return 0;

    var added = 0;
    for (final id in ids) {
      final entity = await AssetEntity.fromId(id);
      if (entity == null) continue;
      try {
        final ok = await PhotoManager.editor.copyAssetToPath(
          asset: entity,
          pathEntity: target,
        );
        if (ok) added++;
      } catch (_) {}
    }
    return added;
  }

  static Future<AssetPathEntity?> _findAlbum(String title) async {
    try {
      final list = await PhotoManager.getAssetPathList(
        type: RequestType.common,
        hasAll: false,
        onlyAll: false,
      );
      for (final album in list) {
        if (album.name == title) return album;
      }
    } catch (_) {}
    return null;
  }
}
