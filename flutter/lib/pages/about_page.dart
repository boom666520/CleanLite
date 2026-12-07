import 'package:flutter/material.dart';

import '../store.dart';

class AboutPage extends StatelessWidget {
  const AboutPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF2F2F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF2F2F7),
        surfaceTintColor: Colors.transparent,
        title: const Text('说明'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          AnimatedBuilder(
            animation: Store.instance,
            builder: (context, _) {
              final on = Store.instance.showFavoritesTab;
              return Container(
                padding: const EdgeInsets.fromLTRB(16, 6, 8, 6),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('底部显示「收藏」',
                              style: TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(
                            on ? '关掉后收藏移到「整理」首页，底栏只留三个' : '已隐藏，收藏从「整理」首页进',
                            style: const TextStyle(
                                fontSize: 11.5, color: Colors.black54),
                          ),
                        ],
                      ),
                    ),
                    Switch(
                      value: on,
                      onChanged: (v) => Store.instance.setShowFavoritesTab(v),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          _card(
            '一个只在自己手机上用的照片整理工具。所有处理都在本机完成，不联网、不上传、没有埋点。',
          ),
          const SizedBox(height: 14),
          _card(
            '怎么用\n\n'
            '· 上滑：标记待删，但不会立刻删除\n'
            '· 右滑：保留，跳过\n'
            '· 下滑：收藏\n'
            '· 一轮结束去「待删篮」统一确认，一步到位删除',
          ),
          const SizedBox(height: 14),
          _card(
            '支持的类型\n\n'
            '· 照片、视频、GIF\n'
            '· 按月整理、随机抽 50 张\n'
            '· 按截图 / 视频 / GIF / 收藏筛选',
          ),
          const SizedBox(height: 14),
          _card(
            '关于「清理垃圾」\n\n'
            'Android 的沙盒同样不允许第三方 App 碰别人的缓存和系统日志，所以真正的「一键清理」并不存在。'
            '这里做的是把相册整理快、删得稳——这才是真能省出空间的地方。',
          ),
          const SizedBox(height: 14),
          _card(
            '安全\n\n'
            '· 删除走系统确认，删掉的进「最近删除」，30 天内可恢复\n'
            '· 收藏记录只存在本机\n'
            '· 归类到相册只做「加一份」，不移动、不删除原图（会多占一份空间）',
          ),
          const SizedBox(height: 20),
          const Center(
            child: Text('版本 2.4.1（Android）',
                style: TextStyle(fontSize: 12, color: Colors.black38)),
          ),
        ],
      ),
    );
  }

  Widget _card(String text) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Text(
        text,
        style:
            const TextStyle(fontSize: 13.5, height: 1.7, color: Colors.black87),
      ),
    );
  }
}
