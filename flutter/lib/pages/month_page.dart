import 'package:flutter/material.dart';

import '../media.dart';
import '../photo_service.dart';
import 'swipe_page.dart';

class MonthPage extends StatefulWidget {
  const MonthPage({super.key});

  @override
  State<MonthPage> createState() => _MonthPageState();
}

class _MonthPageState extends State<MonthPage> {
  List<MonthBucket> _buckets = const [];
  bool _loading = true;
  String? _opening;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    await PhotoService.ensurePermission();
    final buckets = await PhotoService.monthBuckets();
    if (!mounted) return;
    setState(() {
      _buckets = buckets;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        surfaceTintColor: Colors.transparent,
        title: const Text('按月整理'),
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _buckets.isEmpty
              ? const Center(
                  child: Text('相册里还没有照片',
                      style: TextStyle(color: Colors.black45)))
              : ListView.separated(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _buckets.length,
                  separatorBuilder: (_, __) => const Divider(
                    height: 1,
                    indent: 16,
                    color: Color(0x11000000),
                  ),
                  itemBuilder: (context, i) {
                    final bucket = _buckets[i];
                    final opening = _opening == bucket.id;
                    return ListTile(
                      tileColor: Colors.white,
                      title: Text(bucket.title,
                          style: const TextStyle(fontSize: 15)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text('${bucket.count}',
                              style: const TextStyle(
                                  fontSize: 13, color: Colors.black45)),
                          const SizedBox(width: 8),
                          if (opening)
                            const SizedBox(
                              width: 16,
                              height: 16,
                              child:
                                  CircularProgressIndicator(strokeWidth: 2),
                            )
                          else
                            const Icon(Icons.chevron_right,
                                size: 18, color: Colors.black26),
                        ],
                      ),
                      onTap: () => _open(bucket),
                    );
                  },
                ),
    );
  }

  Future<void> _open(MonthBucket bucket) async {
    if (_opening != null) return;
    setState(() => _opening = bucket.id);

    final items = await PhotoService.assetsInMonth(bucket);
    if (!mounted) return;
    setState(() => _opening = null);

    if (items.isEmpty) return;
    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SwipePage(title: bucket.title, items: items),
    ));
  }
}
