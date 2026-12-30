import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/certificates/certificate_design.dart';
import '../../../core/certificates/certificate_view.dart';
import '../../../core/errors/app_failure.dart';
import '../../../core/errors/supabase_guard.dart';
import '../domain/certificate.dart';

final certificateRepositoryProvider = Provider<CertificateRepository>(
  (ref) => SupabaseCertificateRepository(),
);

/// Every method throws an [AppFailure] when it fails.
abstract interface class CertificateRepository {
  // For learners.

  /// Null when the course gives no certificate, or is not open.
  Future<CertificateProgress?> fetchProgress(String courseId);

  /// Gives the user the certificate. A second call changes nothing.
  Future<void> claim(String courseId, String name);

  /// Null when the user does not have it.
  Future<Certificate?> fetch(String courseId);

  /// The user's own certificates, the newest first.
  Future<List<CertificateSummary>> fetchOwn({
    required int offset,
    required int limit,
  });

  /// Null when no certificate has this code. Spaces and dashes do not matter.
  Future<CheckedCertificate?> check(String code);

  // For the course's creator, and for admins to read.

  Future<CertificateDesign?> fetchDesign(String courseId);

  /// Null turns the certificate off.
  Future<void> saveDesign(String courseId, CertificateDesign? design);
}

class SupabaseCertificateRepository implements CertificateRepository {
  SupabaseClient get _client => Supabase.instance.client;

  static const _design =
      'template, picture, font, name_x, name_y, name_size, name_color';

  @override
  Future<CertificateProgress?> fetchProgress(String courseId) =>
      guardSupabase(() async {
        final rows = await _client.rpc<List<dynamic>>(
          'get_certificate_progress',
          params: {'p_course_id': courseId},
        );
        if (rows.isEmpty) return null;
        final row = rows.single as Map<String, dynamic>;
        return (
          passed: row['passed_count'] as int,
          total: row['quiz_count'] as int,
        );
      });

  @override
  Future<void> claim(String courseId, String name) => guardSupabase(() async {
    try {
      await _client.rpc<void>(
        'claim_certificate',
        params: {'p_course_id': courseId, 'p_name': name},
      );
    } on PostgrestException catch (error) {
      if (error.code != '23514') rethrow;
      throw const ValidationFailure(ValidationReason.certificateName);
    }
  });

  @override
  Future<Certificate?> fetch(String courseId) => guardSupabase(() async {
    // RLS returns only the user's own.
    final row = await _client
        .from('certificates')
        .select(
          'code, name, course_title, course_language, creator_nickname, '
          'created_at, '
          'design:certificate_designs($_design)',
        )
        .eq('course_id', courseId)
        .maybeSingle();
    return row == null ? null : certificateFromRow(row);
  });

  @override
  Future<List<CertificateSummary>> fetchOwn({
    required int offset,
    required int limit,
  }) => guardSupabase(() async {
    final rows = await _client
        .from('certificates')
        .select('course_id, course_title, course_language, created_at')
        .order('created_at', ascending: false)
        .order('course_id', ascending: true)
        .range(offset, offset + limit - 1);
    return [
      for (final row in rows)
        CertificateSummary(
          courseId: row['course_id'] as String,
          courseTitle: row['course_title'] as String,
          isArabic: row['course_language'] == 'ar',
          date: DateTime.parse(row['created_at'] as String),
        ),
    ];
  });

  @override
  Future<CheckedCertificate?> check(String code) => guardSupabase(() async {
    final rows = await _client.rpc<List<dynamic>>(
      'check_certificate',
      params: {'p_code': code},
    );
    return rows.isEmpty
        ? null
        : _textFromRow(rows.single as Map<String, dynamic>);
  });

  @override
  Future<CertificateDesign?> fetchDesign(String courseId) =>
      guardSupabase(() async {
        final row = await _client
            .from('certificate_designs')
            .select(_design)
            .eq('course_id', courseId)
            .eq('is_current', true)
            .maybeSingle();
        return row == null ? null : CertificateDesign.fromRow(row);
      });

  @override
  Future<void> saveDesign(String courseId, CertificateDesign? design) =>
      guardSupabase(() async {
        try {
          await _client.rpc<void>(
            'save_certificate',
            params: {'p_course_id': courseId, 'p_design': design?.toJson()},
          );
        } on PostgrestException catch (error) {
          if (error.code != '23514') rethrow;
          throw const ValidationFailure(ValidationReason.pictureInvalid);
        }
      });
}

Certificate certificateFromRow(Map<String, dynamic> row) => Certificate(
  design: CertificateDesign.fromRow(row['design'] as Map<String, dynamic>),
  text: _textFromRow(row),
  code: row['code'] as String,
);

CertificateText _textFromRow(Map<String, dynamic> row) => (
  name: row['name'] as String,
  courseTitle: row['course_title'] as String,
  creatorNickname: row['creator_nickname'] as String,
  isArabic: row['course_language'] == 'ar',
  date: DateTime.parse(row['created_at'] as String),
);
