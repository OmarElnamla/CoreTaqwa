import 'package:material_ui/material_ui.dart';

/// Rows that belong together, in one card with thin lines between them.
class ListGroup extends StatelessWidget {
  const ListGroup({required this.children, super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, child) in children.indexed) ...[
          if (index > 0) const Divider(height: 1),
          child,
        ],
      ],
    ),
  );
}
