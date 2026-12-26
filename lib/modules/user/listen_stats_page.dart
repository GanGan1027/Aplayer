import 'package:material_ui/material_ui.dart';

import 'local_listen_stats_view.dart';

/// 本地听歌统计页：数据全部来自本机播放记录，不依赖登录与网络。
class ListenStatsPage extends StatelessWidget {
  const ListenStatsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('听歌统计')),
      body: const LocalListenStatsView(topInset: 0),
    );
  }
}
