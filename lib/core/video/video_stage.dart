import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/generated/app_localizations.dart';
import '../theme/tokens.dart';
import 'lesson_player.dart';

/// YouTube requires the player to be at least this big.
const minPlayerHeight = 200.0;

/// A page with the player fixed at the top and [children] scrolling below it,
/// so that nothing ever covers a playing video. Held sideways, they are next to
/// each other.
class VideoStage extends ConsumerStatefulWidget {
  const VideoStage({
    required this.videoId,
    required this.children,
    this.onReading,
    super.key,
  });

  final String videoId;
  final ValueChanged<PlayerReading>? onReading;
  final List<Widget> children;

  @override
  ConsumerState<VideoStage> createState() => _VideoStageState();
}

class _VideoStageState extends ConsumerState<VideoStage> {
  var _attempt = 0;
  PlayerProblem? _problem;

  void _onReading(PlayerReading reading) {
    if (reading.isPlaying && _problem != null) setState(() => _problem = null);
    widget.onReading?.call(reading);
  }

  void _onProblem(PlayerProblem problem) {
    if (mounted && problem != _problem) setState(() => _problem = problem);
  }

  void _retry() => setState(() {
    _problem = null;
    _attempt++;
  });

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isBeside = Layout.hasTwoPanes(context, constraints);
      final width = constraints.maxWidth * (isBeside ? Layout.firstPane : 1);
      // Always a Flex, so that the video goes on when the phone is turned.
      return Flex(
        direction: isBeside ? Axis.horizontal : Axis.vertical,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: width,
            height: max(
              minPlayerHeight,
              min(width * 9 / 16, constraints.maxHeight * (isBeside ? 1 : 0.6)),
            ),
            child: ref.watch(lessonPlayerBuilderProvider)(
              key: ValueKey(_attempt),
              videoId: widget.videoId,
              onReading: _onReading,
              onProblem: _onProblem,
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(Spacing.md),
              children: [
                if (_problem case final problem?) ...[
                  PlayerProblemNotice(problem: problem, onRetry: _retry),
                  const SizedBox(height: Spacing.md),
                ],
                ...widget.children,
              ],
            ),
          ),
        ],
      );
    },
  );
}

/// Why a video does not play. Shown next to the player, never over it.
class PlayerProblemNotice extends StatelessWidget {
  const PlayerProblemNotice({required this.problem, this.onRetry, super.key});

  final PlayerProblem problem;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final color = Theme.of(context).colorScheme.onErrorContainer;
    final (icon, message) = switch (problem) {
      PlayerProblem.unavailable => (
        Icons.videocam_off_outlined,
        l10n.lessonVideoUnavailable,
      ),
      PlayerProblem.notLoaded => (
        Icons.cloud_off_outlined,
        l10n.lessonVideoNotLoaded,
      ),
    };
    return Semantics(
      liveRegion: true,
      child: Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: Padding(
          padding: const EdgeInsets.all(Spacing.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: Spacing.md,
                children: [
                  Icon(icon, color: color),
                  Expanded(
                    child: Text(message, style: TextStyle(color: color)),
                  ),
                ],
              ),
              if (onRetry != null && problem == PlayerProblem.notLoaded)
                TextButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
            ],
          ),
        ),
      ),
    );
  }
}
