/**
 * 启动画面 - 幸运中奖视频
 * 移动端播放本地 MP4；Web/视频不支持时显示静态回退图 + 淡入动画
 * 可跳过；每个 App 会话只自动播放一次
 */
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

class SplashScreen extends StatefulWidget {
  final VoidCallback onDone;
  const SplashScreen({Key? key, required this.onDone}) : super(key: key);

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  VideoPlayerController? _controller;
  bool _initialized = false;
  bool _closing = false;
  bool _useFallback = false;
  late AnimationController _anim;

  static bool _playedThisSession = false;

  @override
  void initState() {
    super.initState();
    _anim = AnimationController(vsync: this, duration: const Duration(milliseconds: 800))..forward();

    if (_playedThisSession) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) => widget.onDone());
      return;
    }
    _playedThisSession = true;

    // 尝试播放视频；失败则用静态回退图
    _controller = VideoPlayerController.asset('assets/video/lucky_win.mp4');
    _controller!.initialize().then((_) {
      if (_controller!.value.size.width > 0) {
        if (mounted) setState(() => _initialized = true);
        _controller!.setVolume(0);
        _controller!.play();
        _controller!.addListener(_onVideoEvent);
      } else {
        _useFallback = true;
      }
    }).catchError((_) {
      _useFallback = true;
    });

    // 最长 6 秒后自动关闭
    Future.delayed(const Duration(seconds: 6), _close);
  }

  void _onVideoEvent() {
    final c = _controller;
    if (c != null && c.value.isInitialized &&
        c.value.position >= c.value.duration &&
        !_closing) {
      _close();
    }
  }

  void _close() {
    if (_closing) return;
    _closing = true;
    try { _controller?.pause(); } catch (_) {}
    widget.onDone();
  }

  @override
  void dispose() {
    if (_initialized && _controller != null) {
      _controller!.removeListener(_onVideoEvent);
      _controller!.dispose();
    }
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_closing) return const SizedBox.shrink();
    final showVideo = _initialized && !_useFallback;
    return Scaffold(
      backgroundColor: const Color(0xFF1A0A0A),
      body: Stack(
        alignment: Alignment.center,
        children: [
          Positioned.fill(
            child: showVideo
                ? FittedBox(
                    fit: BoxFit.cover,
                    child: SizedBox(
                      width: _controller!.value.size.width,
                      height: _controller!.value.size.height,
                      child: VideoPlayer(_controller!),
                    ),
                  )
                : FadeTransition(
                    opacity: _anim,
                    child: Image.asset(
                      'assets/video/splash_fallback.png',
                      width: double.infinity,
                      height: double.infinity,
                      fit: BoxFit.cover,
                    ),
                  ),
          ),
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            right: 16,
            child: TextButton(
              onPressed: _close,
              style: TextButton.styleFrom(
                backgroundColor: Colors.black45,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                  side: const BorderSide(color: Colors.white54),
                ),
              ),
              child: const Text('跳过 ▶', style: TextStyle(color: Colors.white, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }
}
