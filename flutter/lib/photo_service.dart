import 'dart:math';

import 'package:photo_manager/photo_manager.dart';

import 'media.dart';

/// 相册读写的唯一入口。所有操作都在本机，不走网络。
class PhotoService {
  static AssetPathEntity? _allAlbum;

  // 整库列表只取一次，30 秒内重复进按月/随机直接用缓存，
  // 否则每点一个月都要把全库 id 从系统搬一遍，点一次卡一次。
  static List<AssetEntity>? _allCache;
  static DateTime _cacheAt = DateTime.fromMillisecondsSinceEpoch(0);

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

  static Future<List<AssetEntity>> allAssets({bool force = false}) async {
    final cached = _allCache;
    if (!force &&
        cached != null &&
        DateTime.now().difference(_cacheAt).inSeconds < 30) {
      return cached;
    }
    final album = await _albumAll();
    if (album == null) return const [];
    final total = await album.assetCountAsync;
    if (total <= 0) return const [];
    final list = await album.getAssetListRange(start: 0, end: total);
    _allCache = list;
    _cacheAt = DateTime.now();
    return list;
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

  /// 写入系统「收藏」。Android 11+ 走 MediaStore 的 IS_FAVORITE 字段。
  static Future<bool> setFavorite(String id, bool value) async {
    final entity = await AssetEntity.fromId(id);
    if (entity == null) return false;
    try {
      await PhotoManager.editor.android.favoriteAsset(
        entity: entity,
        favorite: value,
      );
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<AssetPathEntity?> findAlbum(String title) async {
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

  /// 复制进已有相册（Android 上会多占一份空间）。没有同名相册时返回 -1。
  static Future<int> addToAlbum(List<String> ids, String title) async {
    if (ids.isEmpty) return 0;
    final target = await findAlbum(title);
    if (target == null) return -1;

    var added = 0;
    for (final id in ids) {
      final entity = await AssetEntity.fromId(id);
      if (entity == null) continue;
      try {
        await PhotoManager.editor.copyAssetToPath(
          asset: entity,
          pathEntity: target,
        );
        added++;
      } catch (_) {}
    }
    return added;
  }
}
