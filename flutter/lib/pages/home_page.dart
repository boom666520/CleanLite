import 'package:flutter/material.dart';

import '../media.dart';
import '../photo_service.dart';
import '../store.dart';
import '../widgets.dart';
import 'about_page.dart';
import 'basket_page.dart';
import 'month_page.dart';
import 'search_page.dart';
import 'swipe_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  bool _loading = false;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Store.instance,
      builder: (context, _) {
        final basketCount = Store.instance.basket.length;
        return Scaffold(
          backgroundColor: const Color(0xFFF2F2F7),
          body: SafeArea(
            child: Stack(
              children: [
                ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    const Text('净空间',
                        style: TextStyle(
                            fontSize: 32, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 16),
                    const Text('照片太多，一张张删太费劲',
                        style: TextStyle(
                            fontSize: 17, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 6),
                    const Text(
                      '像刷卡片一样，三秒处理一张。所有处理都在本机完成，不上传任何照片。',
                      style: TextStyle(fontSize: 13, color: Colors.black54),
                    ),
                    const SizedBox(height: 18),
                    _tap(context, MonthPage(), const EntryCard(
                      title: '按月整理',
                      subtitle: '从某个月开始，一张张划过去',
                      icon: Icons.calendar_month,
                      tint: Color(0xFF0A84FF),
                    )),
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: _startRandom,
                      child: const EntryCard(
                        title: '随机 50 张',
                        subtitle: '从全库随机抽，适合日常清理',
                        icon: Icons.shuffle,
                        tint: Color(0xFFFF9F0A),
                      ),
                    ),
                    const SizedBox(height: 12),
                    _tap(context, const BasketPage(), EntryCard(
                      title: '待删篮',
                      subtitle: basketCount == 0
                          ? '还没有标记要删的'
                          : '$basketCount 项等你确认',
                      icon: Icons.delete,
                      tint: const Color(0xFFFF453A),
                    )),
                    const SizedBox(height: 12),
                    _tap(context, const SearchPage(), const EntryCard(
                      title: '搜索',
                      subtitle: '按类型、按日期找照片',
                      icon: Icons.search,
                      tint: Color(0xFF30D158),
                    )),
                    const SizedBox(height: 12),
                    _tap(context, const AboutPage(), const EntryCard(
                      title: '说明',
                      subtitle: '能做什么、数据去哪了',
                      icon: Icons.info_outline,
                      tint: Color(0xFF8E8E93),
                    )),
                    const SizedBox(height: 20),
                    const Text(
                      '上滑标记待删 · 右滑保留 · 下滑收藏\n标记只是记账，真正删除要去待删篮统一确认',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 12, color: Colors.black45, height: 1.6),
                    ),
                  ],
                ),
                if (_loading)
                  Positioned.fill(
                    child: Container(
                      color: Colors.black.withOpacity(0.15),
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                              SizedBox(width: 12),
                              Text('正在读取相册…',
                                  style: TextStyle(fontSize: 14)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _tap(BuildContext context, Widget page, EntryCard card) {
    return GestureDetector(
      onTap: () => Navigator.of(context)
          .push(MaterialPageRoute(builder: (_) => page)),
      child: card,
    );
  }

  Future<void> _startRandom() async {
    if (_loading) return;
    setState(() => _loading = true);

    final ok = await PhotoService.ensurePermission();
    if (!ok) {
      if (mounted) {
        setState(() => _loading = false);
        _toast('没有相册权限，请到系统设置里开启「照片和视频」权限');
      }
      return;
    }

    final List<MediaItem> items;
    try {
      items = await PhotoService.randomItems(limit: 50);
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _toast('读取失败：$e');
      }
      return;
    }

    if (!mounted) return;
    setState(() => _loading = false);

    if (items.isEmpty) {
      _toast('相册里没有可处理的照片');
      return;
    }

    Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => SwipePage(title: '随机整理', items: items),
    ));
  }

  void _toast(String text) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(text)));
  }
}
