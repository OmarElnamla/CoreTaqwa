import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfx/pdfx.dart';

import '../../l10n/generated/app_localizations.dart';
import '../widgets/state_views.dart';

/// Shows the PDF at [path] on the phone, starting at [firstPage]. Reports the
/// page in view and the number of pages.
typedef BookViewBuilder = Widget Function({
  required String path,
  required int firstPage,
  required void Function(int page, int pageCount) onPage,
});

/// The only place that uses the PDF package. Tests replace it.
final bookViewBuilderProvider = Provider<BookViewBuilder>(
  (ref) =>
      ({required path, required firstPage, required onPage}) =>
          _PdfBook(path: path, firstPage: firstPage, onPage: onPage),
);

class _PdfBook extends StatefulWidget {
  const _PdfBook({
    required this.path,
    required this.firstPage,
    required this.onPage,
  });

  final String path;
  final int firstPage;
  final void Function(int page, int pageCount) onPage;

  @override
  State<_PdfBook> createState() => _PdfBookState();
}

class _PdfBookState extends State<_PdfBook> {
  late final _controller = PdfControllerPinch(
    document: PdfDocument.openFile(widget.path),
    initialPage: widget.firstPage,
  );
  int? _pageCount;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _onLoaded(PdfDocument document) {
    final count = _pageCount = document.pagesCount;
    widget.onPage(widget.firstPage.clamp(1, count), count);
  }

  @override
  Widget build(BuildContext context) => PdfViewPinch(
    controller: _controller,
    backgroundDecoration: BoxDecoration(
      color: Theme.of(context).colorScheme.surfaceContainer,
    ),
    onDocumentLoaded: _onLoaded,
    onPageChanged: (page) {
      if (_pageCount case final count?) widget.onPage(page, count);
    },
    builders: PdfViewPinchBuilders<DefaultBuilderOptions>(
      options: const DefaultBuilderOptions(),
      documentLoaderBuilder: (_) =>
          const Center(child: CircularProgressIndicator()),
      errorBuilder: (context, _) => MessageView(
        icon: Icons.menu_book_outlined,
        message: AppLocalizations.of(context).bookUnreadable,
      ),
    ),
  );
}
