import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/presentation/auth_controller.dart';
import '../data/profile_repository.dart';
import '../domain/creator_card.dart';

/// Picture and learners of a user, by user ID. Null when there is nothing to
/// show, for example because their last course closed.
final creatorCardProvider = FutureProvider.autoDispose
    .family<CreatorCard?, String>((ref, userId) async {
      if (ref.watch(currentUserIdProvider) == null) return null;
      return ref.watch(profileRepositoryProvider).fetchCreatorCard(userId);
    });
