import 'package:photo_manager/photo_manager.dart';

enum MediaKind { photo, video, live, gif }

extension MediaKindLabel on MediaKind {
  String get label {
    switch (this) {
      case MediaKind.photo:
        return '照片';
      case MediaKind.video:
        return '视频';
      case MediaKind.live:
        return '实况';
      case MediaKind.gif:
        return 'GIF';
    }
  }
}

class MediaItem {
  final AssetEntity asset;

  const MediaItem(this.asset);

  String get id => asset.id;

  DateTime get date => asset.createDateTime;

  MediaKind get kind {
    if (asset.type == AssetType.video) return MediaKind.video;
    if (asset.isLivePhoto) return MediaKind.live;
    final title = (asset.title ?? '').toLowerCase();
    if (title.endsWith('.gif')) return MediaKind.gif;
    return MediaKind.photo;
  }

  bool get isScreenshot {
    final path = (asset.relativePath ?? '').toLowerCase();
    final title = (asset.title ?? '').toLowerCase();
    return path.contains('screenshot') ||
        title.startsWith('screenshot') ||
        path.contains('截屏');
  }

  String get durationText {
    final total = asset.duration;
    if (total <= 0) return '';
    return '${total ~/ 60}:${(total % 60).toString().padLeft(2, '0')}';
  }

  String get dateText {
    final d = date;
    return '${d.year}.${_two(d.month)}.${_two(d.day)}';
  }

  static String _two(int v) => v.toString().padLeft(2, '0');
}

class MonthBucket {
  final int year;
  final int month;
  final int count;

  const MonthBucket(this.year, this.month, this.count);

  String get id => '$year-$month';

  String get title => '$year 年 $month 月';
}
