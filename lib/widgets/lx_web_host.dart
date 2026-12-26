import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../services/lx/lx_source_engine.dart';

/// 挂在 App 根部的一个 1x1 隐藏 WebView，用来执行 LX 自定义源。
class LxWebHost extends StatefulWidget {
  const LxWebHost({super.key});

  @override
  State<LxWebHost> createState() => _LxWebHostState();
}

class _LxWebHostState extends State<LxWebHost> {
  late final WebViewController _controller;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setBackgroundColor(const Color(0x00000000));
    unawaited(LxSourceEngine.instance.bind(_controller));
  }

  @override
  Widget build(BuildContext context) {
    return WebViewWidget(controller: _controller);
  }
}
