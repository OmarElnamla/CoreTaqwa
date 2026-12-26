import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/domain/auth_status.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/profile_repository.dart';

/// The signed-in user's nickname. Null for guests and when none is chosen yet.
final nicknameControllerProvider =
    AsyncNotifierProvider<NicknameController, String?>(NicknameController.new);

class NicknameController extends AsyncNotifier<String?> {
  @override
  Future<String?> build() async {
    final status = ref.watch(authControllerProvider);
    if (status is! Registered) return null;
    return ref.watch(profileRepositoryProvider).fetchNickname(status.userId);
  }

  Future<void> save(String nickname) async {
    final userId = ref.read(authControllerProvider).userId;
    if (userId == null) return;
    await ref.read(profileRepositoryProvider).saveNickname(userId, nickname);
    state = AsyncData(nickname);
  }
}
