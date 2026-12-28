import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/certificates/certificate_design.dart';
import '../../../core/widgets/paged_list.dart';
import '../../auth/presentation/auth_controller.dart';
import '../data/certificate_repository.dart';
import '../domain/certificate.dart';

/// By course ID. Null when the course gives no certificate.
final certificateProgressProvider = FutureProvider.autoDispose
    .family<CertificateProgress?, String>((ref, courseId) async {
      if (ref.watch(currentUserIdProvider) == null) return null;
      return ref.watch(certificateRepositoryProvider).fetchProgress(courseId);
    });

/// By course ID. Null when the user does not have it.
final certificateProvider = FutureProvider.autoDispose
    .family<Certificate?, String>((ref, courseId) async {
      if (ref.watch(currentUserIdProvider) == null) return null;
      return ref.watch(certificateRepositoryProvider).fetch(courseId);
    });

/// By course ID, for its creator and for admins.
final certificateDesignProvider = FutureProvider.autoDispose
    .family<CertificateDesign?, String>((ref, courseId) async {
      if (ref.watch(currentUserIdProvider) == null) return null;
      return ref.watch(certificateRepositoryProvider).fetchDesign(courseId);
    });

final ownCertificatesProvider =
    AsyncNotifierProvider.autoDispose<
      OwnCertificates,
      PagedList<CertificateSummary>
    >(OwnCertificates.new);

class OwnCertificates extends PagedNotifier<CertificateSummary> {
  @override
  bool watchDependencies() => ref.watch(currentUserIdProvider) != null;

  @override
  Future<List<CertificateSummary>> fetchPage({
    required int offset,
    required int limit,
  }) => ref
      .read(certificateRepositoryProvider)
      .fetchOwn(offset: offset, limit: limit);

  @override
  String idOf(CertificateSummary item) => item.courseId;
}
