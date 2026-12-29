import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/errors/app_failure.dart';
import '../../../core/files/book_view.dart';
import '../../../core/files/course_file.dart';
import '../../../core/links/links.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';
import '../../courses/data/course_file_repository.dart';
import 'book_progress_controller.dart';

/// Opens a book. Without a [lessonId] nothing is saved, as for an admin who
/// checks a course.
Future<void> openBookReader(
  BuildContext context, {
  required CourseFile file,
  String? lessonId,
  int? firstPage,
}) => Navigator.of(context, rootNavigator: true).push(
  MaterialPageRoute<void>(
    builder: (_) => BookReaderScreen(
      file: file,
      lessonId: lessonId,
      firstPage: firstPage ?? 1,
    ),
  ),
);

/// Downloads a book, shows it and notes which pages were read.
class BookReaderScreen extends ConsumerStatefulWidget {
  const BookReaderScreen({
    required this.file,
    required this.lessonId,
    required this.firstPage,
    super.key,
  });

  /// A page counts as read when it was in view this long, so that leafing
  /// through a book reads nothing.
  static const readAfter = Duration(seconds: 3);
  static const saveEvery = Duration(seconds: 10);

  final CourseFile file;
  final String? lessonId;
  final int firstPage;

  @override
  ConsumerState<BookReaderScreen> createState() => _BookReaderScreenState();
}

class _BookReaderScreenState extends ConsumerState<BookReaderScreen> {
  // Read once, because `ref` cannot be used in dispose.
  late final _progress = ref.read(bookProgressControllerProvider.notifier);
  late final Timer _saving;
  Timer? _reading;
  String? _path;
  AppFailure? _failure;
  double? _share;
  int? _page;
  int? _pageCount;
  int? _savedPage;
  final _read = <int>{};

  @override
  void initState() {
    super.initState();
    _progress;
    _saving = Timer.periodic(BookReaderScreen.saveEvery, (_) => _save());
    unawaited(_load());
  }

  @override
  void dispose() {
    _saving.cancel();
    _reading?.cancel();
    // Saving tells other pages, which must wait until this one is gone.
    Future.microtask(_save);
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final path = await ref
          .read(courseFileRepositoryProvider)
          .openBook(
            widget.file,
            onProgress: (share) {
              // Not for every small piece of the file.
              if (mounted && ((share ?? 0) - (_share ?? 0)).abs() >= 0.02) {
                setState(() => _share = share);
              }
            },
          );
      if (mounted) setState(() => _path = path);
    } catch (error) {
      if (mounted) setState(() => _failure = asFailure(error));
    }
  }

  void _retry() {
    setState(() {
      _failure = null;
      _share = null;
    });
    unawaited(_load());
  }

  void _onPage(int page, int pageCount) {
    if (!mounted || (page == _page && pageCount == _pageCount)) return;
    setState(() {
      _page = page;
      _pageCount = pageCount;
    });
    _reading?.cancel();
    _reading = Timer(BookReaderScreen.readAfter, () => _read.add(page));
  }

  void _save() {
    final page = _page;
    final lessonId = widget.lessonId;
    if (page == null || lessonId == null) return;
    if (_read.isEmpty && page == _savedPage) return;
    _progress.add(
      lessonId,
      pages: {..._read},
      lastPage: page,
      pageCount: _pageCount!,
    );
    _read.clear();
    _savedPage = page;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final page = _page;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          page == null ? l10n.bookTitle : l10n.bookPage(page, _pageCount!),
        ),
      ),
      body: SafeArea(
        child: switch ((_failure, _path)) {
          (final failure?, _) => _BookProblem(
            failure: failure,
            page: widget.file.drivePage,
            onRetry: _retry,
          ),
          (_, final path?) => ref.watch(bookViewBuilderProvider)(
            path: path,
            firstPage: widget.firstPage,
            onPage: _onPage,
          ),
          _ => Center(
            child: Padding(
              padding: const EdgeInsets.all(Spacing.xl),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: Spacing.md,
                children: [
                  LinearProgressIndicator(value: _share),
                  Text(l10n.bookLoading, textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        },
      ),
    );
  }
}

/// Why the book did not open, with the way to Google Drive if it is there.
class _BookProblem extends ConsumerWidget {
  const _BookProblem({
    required this.failure,
    required this.page,
    required this.onRetry,
  });

  final AppFailure failure;
  final Uri? page;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final page = this.page;
    if (failure is! ValidationFailure || page == null) {
      return ErrorView(error: failure, onRetry: onRetry);
    }
    return MessageView(
      icon: Icons.menu_book_outlined,
      message: l10n.bookUnreadable,
      actions: [
        FilledButton(
          onPressed: () => openLink(context, ref, page),
          child: Text(l10n.fileOpenDrive),
        ),
        OutlinedButton(onPressed: onRetry, child: Text(l10n.commonRetry)),
      ],
    );
  }
}
