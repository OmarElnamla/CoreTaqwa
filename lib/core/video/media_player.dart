import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:video_player/video_player.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import 'lesson_player.dart';

typedef MediaPlayerBuilder = Widget Function({
  required Future<Uri> Function() address,
  required bool isAudio,
  required ValueChanged<PlayerReading> onReading,
  Key? key,
});

/// Tests replace this, because the real player needs a phone.
final mediaPlayerBuilderProvider = Provider<MediaPlayerBuilder>(
  (ref) => FileMediaPlayer.new,
);

/// Plays a creator's own MP4 or MP3 file. The only widget that knows the
/// package. It never plays videos from YouTube.
class FileMediaPlayer extends StatefulWidget {
  const FileMediaPlayer({
    required this.address,
    required this.isAudio,
    required this.onReading,
    super.key,
  });

  /// Asked again for every try, because an address works for a limited time.
  final Future<Uri> Function() address;
  final bool isAudio;
  final ValueChanged<PlayerReading> onReading;

  @override
  State<FileMediaPlayer> createState() => _FileMediaPlayerState();
}

class _FileMediaPlayerState extends State<FileMediaPlayer> {
  VideoPlayerController? _controller;
  var _hasFailed = false;
  var _isFullScreen = false;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // It must not go on behind another page.
    if (!(ModalRoute.isCurrentOf(context) ?? true) && !_isFullScreen) {
      _controller?.pause();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _load({Duration at = Duration.zero}) async {
    final old = _controller;
    setState(() {
      _controller = null;
      _hasFailed = false;
    });
    await old?.dispose();
    VideoPlayerController? controller;
    try {
      final address = await widget.address();
      if (!mounted) return;
      controller = VideoPlayerController.networkUrl(address);
      await controller.initialize().timeout(const Duration(seconds: 40));
      if (at > Duration.zero) await controller.seekTo(at);
    } catch (_) {
      // No connection, a file that is not public, or an unknown format.
      await controller?.dispose();
      if (mounted) setState(() => _hasFailed = true);
      return;
    }
    if (!mounted) {
      await controller.dispose();
      return;
    }
    controller.addListener(_onChange);
    setState(() => _controller = controller);
  }

  void _onChange() {
    final value = _controller?.value;
    if (value == null || !mounted) return;
    if (value.hasError) {
      if (!_hasFailed) setState(() => _hasFailed = true);
      return;
    }
    widget.onReading(
      PlayerReading(
        position: value.position.inMilliseconds / 1000,
        duration: value.duration.inMilliseconds / 1000,
        isPlaying: value.isPlaying && !value.isBuffering,
        rate: value.playbackSpeed,
      ),
    );
  }

  Future<void> _showFullScreen(VideoPlayerController controller) async {
    _isFullScreen = true;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => _FullScreen(controller: controller),
      ),
    );
    _isFullScreen = false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final controller = _controller;
    if (_hasFailed) {
      return ColoredBox(
        color: colors.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.mediaNotLoaded,
                  style: TextStyle(color: colors.onErrorContainer),
                ),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: () =>
                        _load(at: controller?.value.position ?? Duration.zero),
                    child: Text(l10n.commonRetry),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }
    return ColoredBox(
      color: colors.surfaceContainer,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.isAudio)
            LayoutBuilder(
              builder: (context, constraints) => ColoredBox(
                color: Colors.black,
                child: SizedBox(
                  height: (constraints.maxWidth * 9 / 16).clamp(
                    0,
                    MediaQuery.sizeOf(context).height * 0.4,
                  ),
                  child: Center(
                    child: controller == null
                        ? const CircularProgressIndicator()
                        : AspectRatio(
                            aspectRatio: controller.value.aspectRatio,
                            child: VideoPlayer(controller),
                          ),
                  ),
                ),
              ),
            ),
          if (controller == null)
            Padding(
              padding: const EdgeInsets.all(Spacing.md),
              child: LinearProgressIndicator(
                semanticsLabel: l10n.commonLoading,
              ),
            )
          else
            _Controls(
              controller: controller,
              onFullScreen: widget.isAudio
                  ? null
                  : () => _showFullScreen(controller),
              fullScreenIcon: Icons.fullscreen,
              fullScreenLabel: l10n.mediaFullScreen,
            ),
        ],
      ),
    );
  }
}

/// Play, position, speed and full screen.
class _Controls extends StatelessWidget {
  const _Controls({
    required this.controller,
    required this.onFullScreen,
    required this.fullScreenIcon,
    required this.fullScreenLabel,
  });

  /// The server accepts progress up to double speed.
  static const _speeds = [0.75, 1.0, 1.25, 1.5, 2.0];

  final VideoPlayerController controller;

  /// Null for sound.
  final VoidCallback? onFullScreen;
  final IconData fullScreenIcon;
  final String fullScreenLabel;

  static String _time(Duration time) {
    String two(int number) => '$number'.padLeft(2, '0');
    final minutes = time.inMinutes % 60;
    final seconds = two(time.inSeconds % 60);
    return time.inHours > 0
        ? '${time.inHours}:${two(minutes)}:$seconds'
        : '$minutes:$seconds';
  }

  static String _speed(double speed) =>
      '${speed == speed.roundToDouble() ? speed.round() : speed}×';

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Players run from left to right in every language.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ValueListenableBuilder(
        valueListenable: controller,
        builder: (context, value, _) {
          final total = value.duration.inMilliseconds.toDouble();
          final position = value.position.inMilliseconds
              .toDouble()
              .clamp(0, total)
              .toDouble();
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: Spacing.sm),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Semantics(
                  label: l10n.mediaPosition,
                  child: Slider(
                    value: position,
                    max: total <= 0 ? 1 : total,
                    onChanged: total <= 0
                        ? null
                        : (value) => controller.seekTo(
                            Duration(milliseconds: value.round()),
                          ),
                    semanticFormatterCallback: (value) =>
                        _time(Duration(milliseconds: value.round())),
                  ),
                ),
                Row(
                  spacing: Spacing.sm,
                  children: [
                    IconButton.filled(
                      onPressed: value.isPlaying
                          ? controller.pause
                          : controller.play,
                      tooltip: value.isPlaying
                          ? l10n.mediaPause
                          : l10n.mediaPlay,
                      icon: Icon(
                        value.isPlaying ? Icons.pause : Icons.play_arrow,
                      ),
                    ),
                    Expanded(
                      child: Text(
                        '${_time(value.position)} / ${_time(value.duration)}',
                      ),
                    ),
                    PopupMenuButton<double>(
                      tooltip: l10n.mediaSpeed,
                      initialValue: value.playbackSpeed,
                      onSelected: controller.setPlaybackSpeed,
                      itemBuilder: (_) => [
                        for (final speed in _speeds)
                          PopupMenuItem(
                            value: speed,
                            child: Text(_speed(speed)),
                          ),
                      ],
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: 48,
                          minWidth: 48,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: Text(_speed(value.playbackSpeed)),
                        ),
                      ),
                    ),
                    if (onFullScreen != null)
                      IconButton(
                        onPressed: onFullScreen,
                        tooltip: fullScreenLabel,
                        icon: Icon(fullScreenIcon),
                      ),
                  ],
                ),
                const SizedBox(height: Spacing.xs),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _FullScreen extends StatefulWidget {
  const _FullScreen({required this.controller});

  final VideoPlayerController controller;

  @override
  State<_FullScreen> createState() => _FullScreenState();
}

class _FullScreenState extends State<_FullScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (widget.controller.value.aspectRatio > 1) {
      SystemChrome.setPreferredOrientations([
        DeviceOrientation.landscapeLeft,
        DeviceOrientation.landscapeRight,
      ]);
    }
  }

  @override
  void dispose() {
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    SystemChrome.setPreferredOrientations([]);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Theme(
    data: AppTheme.build(
      Brightness.dark,
      isArabic: Localizations.localeOf(context).languageCode == 'ar',
    ),
    child: Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: AspectRatio(
                  aspectRatio: widget.controller.value.aspectRatio,
                  child: VideoPlayer(widget.controller),
                ),
              ),
            ),
            _Controls(
              controller: widget.controller,
              onFullScreen: () => Navigator.pop(context),
              fullScreenIcon: Icons.fullscreen_exit,
              fullScreenLabel: AppLocalizations.of(context)
                  .mediaCloseFullScreen,
            ),
          ],
        ),
      ),
    ),
  );
}
