import 'dart:async';

import 'package:flutter/material.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

class MarketingVideoPreview extends StatefulWidget {
  final String path;
  final ValueChanged<Duration>? onPosition;
  final Widget? overlay;

  const MarketingVideoPreview({
    super.key,
    required this.path,
    this.onPosition,
    this.overlay,
  });

  @override
  State<MarketingVideoPreview> createState() => _MarketingVideoPreviewState();
}

class _MarketingVideoPreviewState extends State<MarketingVideoPreview> {
  late final Player _player;
  late final VideoController _controller;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  bool _playing = false;
  final List<StreamSubscription<dynamic>> _subs = [];

  @override
  void initState() {
    super.initState();
    _player = Player();
    _controller = VideoController(_player);
    _subs.add(
      _player.stream.position.listen((d) {
        if (!mounted) return;
        setState(() => _position = d);
        widget.onPosition?.call(d);
      }),
    );
    _subs.add(
      _player.stream.duration.listen((d) {
        if (mounted) setState(() => _duration = d);
      }),
    );
    _subs.add(
      _player.stream.playing.listen((p) {
        if (mounted) setState(() => _playing = p);
      }),
    );
    _player.open(Media(widget.path), play: false);
  }

  @override
  void didUpdateWidget(MarketingVideoPreview old) {
    super.didUpdateWidget(old);
    if (old.path != widget.path) {
      _player.open(Media(widget.path), play: false);
    }
  }

  @override
  void dispose() {
    for (final s in _subs) {
      s.cancel();
    }
    _player.dispose();
    super.dispose();
  }

  String _fmt(Duration d) {
    final m = d.inMinutes.toString().padLeft(2, '0');
    final s = (d.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final maxMs = _duration.inMilliseconds.toDouble();
    return Column(
      key: const Key('studio_video_preview'),
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Video(controller: _controller, controls: NoVideoControls),
                if (widget.overlay != null) widget.overlay!,
              ],
            ),
          ),
        ),
        Row(
          children: [
            IconButton(
              key: const Key('studio_preview_play'),
              onPressed: () => _playing ? _player.pause() : _player.play(),
              icon: Icon(_playing ? Icons.pause : Icons.play_arrow),
            ),
            Text('${_fmt(_position)} / ${_fmt(_duration)}'),
            Expanded(
              child: Slider(
                key: const Key('studio_preview_scrub'),
                value: maxMs <= 0
                    ? 0
                    : _position.inMilliseconds.clamp(0, maxMs).toDouble(),
                max: maxMs <= 0 ? 1 : maxMs,
                onChanged: maxMs <= 0
                    ? null
                    : (v) => _player.seek(Duration(milliseconds: v.round())),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
