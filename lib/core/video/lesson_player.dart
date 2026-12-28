import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:youtube_player/youtube_player.dart';

/// What the player is doing at one moment. Times are in seconds.
class PlayerReading {
  const PlayerReading({
    required this.position,
    required this.duration,
    required this.isPlaying,
    this.rate = 1,
  });

  final double position;

  /// 0 until the player knows the length of the video.
  final double duration;
  final bool isPlaying;
  final double rate;
}

enum PlayerProblem {
  /// Removed, private, or its owner does not allow other apps to play it.
  unavailable,

  /// The player could not load, usually because there is no connection.
  notLoaded,
}

typedef LessonPlayerBuilder = Widget Function({
  required String videoId,
  required ValueChanged<PlayerReading> onReading,
  required ValueChanged<PlayerProblem> onProblem,
  Key? key,
});

/// Tests replace this, because the real player needs a phone.
final lessonPlayerBuilderProvider = Provider<LessonPlayerBuilder>(
  (ref) => YoutubeLessonPlayer.new,
);

/// The official YouTube player. The only widget that knows the package.
class YoutubeLessonPlayer extends StatefulWidget {
  const YoutubeLessonPlayer({
    required this.videoId,
    required this.onReading,
    required this.onProblem,
    super.key,
  });

  final String videoId;
  final ValueChanged<PlayerReading> onReading;
  final ValueChanged<PlayerProblem> onProblem;

  @override
  State<YoutubeLessonPlayer> createState() => _YoutubeLessonPlayerState();
}

class _YoutubeLessonPlayerState extends State<YoutubeLessonPlayer> {
  YoutubePlayerController? _controller;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // YouTube does not allow playback in the background.
    _lifecycle = AppLifecycleListener(onHide: () => _controller?.pauseVideo());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _controller ??= _createController(
      Localizations.localeOf(context).languageCode,
    );
    // Nothing may cover a playing video, and it must not go on behind another
    // page, such as the trailer behind the first lesson.
    if (!(ModalRoute.isCurrentOf(context) ?? true)) _controller!.pauseVideo();
  }

  YoutubePlayerController _createController(String languageCode) {
    final controller = YoutubePlayerController.fromVideoId(
      videoId: widget.videoId,
      params: YoutubePlayerParams(
        interfaceLanguage: languageCode,
        captionLanguage: languageCode,
        enableCaption: false,
        strictRelatedVideos: true,
      ),
    );
    controller.listen((value) {
      final problem = switch (value) {
        YoutubePlayerValue(
          error: YoutubeError.videoNotFound || YoutubeError.notEmbeddable,
        ) =>
          PlayerProblem.unavailable,
        YoutubePlayerValue(hasError: true) ||
        YoutubePlayerValue(loadError: != null) => PlayerProblem.notLoaded,
        _ => null,
      };
      if (problem != null) widget.onProblem(problem);
      _report(controller);
    });
    controller.videoStateStream.listen((_) => _report(controller));
    return controller;
  }

  void _report(YoutubePlayerController controller) {
    if (!mounted) return;
    // The player also suggests other videos. Those do not count.
    final playingId = controller.videoData.videoId;
    if (playingId.isNotEmpty && playingId != widget.videoId) {
      widget.onReading(
        const PlayerReading(position: 0, duration: 0, isPlaying: false),
      );
      return;
    }
    widget.onReading(
      PlayerReading(
        position: controller.currentTime,
        duration: controller.duration,
        isPlaying: controller.playerState == PlayerState.playing,
        rate: controller.playbackRate,
      ),
    );
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _controller?.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => YoutubePlayer(controller: _controller!);
}
