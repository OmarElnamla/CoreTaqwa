import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/state_views.dart';
import '../../../l10n/generated/app_localizations.dart';

/// Placeholder. The course list arrives in Phase 2.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(l10n.navHome)),
      body: MessageView(
        icon: Icons.video_library_outlined,
        message: l10n.homeEmpty,
      ),
    );
  }
}
