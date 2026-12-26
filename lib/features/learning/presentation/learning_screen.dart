import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/routes.dart';
import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Placeholder. Started courses arrive in Phase 2.
class LearningScreen extends StatelessWidget {
  const LearningScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navLearning)),
      body: MessageView(
        icon: Icons.menu_book_outlined,
        message: l10n.learningEmpty,
        actions: [
          OutlinedButton(
            onPressed: () => context.go(Routes.home),
            child: Text(l10n.learningBrowse),
          ),
        ],
      ),
    );
  }
}
