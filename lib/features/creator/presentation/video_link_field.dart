import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/tokens.dart';
import '../../../core/video/lesson_player.dart';
import '../../../core/video/video_stage.dart';
import '../../../core/widgets/youtube_logo.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../domain/youtube_link.dart';

/// A YouTube link with a preview. The form around it refuses a link that is
/// not a video, and a video that other apps may not play.
class VideoLinkField extends ConsumerStatefulWidget {
  const VideoLinkField({
    required this.controller,
    required this.label,
    required this.helper,
    this.isRequired = true,
    super.key,
  });

  final TextEditingController controller;
  final String label;
  final String helper;
  final bool isRequired;

  @override
  ConsumerState<VideoLinkField> createState() => _VideoLinkFieldState();
}

class _VideoLinkFieldState extends ConsumerState<VideoLinkField> {
  final _field = GlobalKey<FormFieldState<String>>();
  late String? _videoId = videoIdFromLink(widget.controller.text);
  PlayerProblem? _problem;

  void _onChanged(String text) {
    final id = videoIdFromLink(text);
    if (id == _videoId) return;
    setState(() {
      _videoId = id;
      _problem = null;
    });
  }

  void _setProblem(PlayerProblem? problem) {
    if (!mounted || problem == _problem) return;
    setState(() => _problem = problem);
    // The field explains a video that cannot be used.
    _field.currentState?.validate();
  }

  String? _validate(String? value) {
    final l10n = AppLocalizations.of(context);
    final text = value ?? '';
    if (!widget.isRequired && text.trim().isEmpty) return null;
    if (videoIdFromLink(text) == null) return l10n.creatorLinkInvalid;
    return _problem == PlayerProblem.unavailable
        ? l10n.lessonVideoUnavailable
        : null;
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: Spacing.sm,
    children: [
      TextFormField(
        key: _field,
        controller: widget.controller,
        textDirection: TextDirection.ltr,
        decoration: InputDecoration(
          labelText: widget.label,
          helperText: widget.helper,
        ),
        keyboardType: TextInputType.url,
        autocorrect: false,
        onChanged: _onChanged,
        // Explains a bad link as soon as it was pasted.
        autovalidateMode: AutovalidateMode.onUserInteraction,
        validator: _validate,
      ),
      if (_videoId case final videoId?) ...[
        LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            height: max(minPlayerHeight, constraints.maxWidth * 9 / 16),
            child: ref.watch(lessonPlayerBuilderProvider)(
              key: ValueKey(videoId),
              videoId: videoId,
              onReading: (reading) {
                if (reading.isPlaying) _setProblem(null);
              },
              onProblem: _setProblem,
            ),
          ),
        ),
        YouTubeLogo(videoId: videoId),
      ],
      if (_problem == PlayerProblem.notLoaded)
        const PlayerProblemNotice(problem: PlayerProblem.notLoaded),
    ],
  );
}
