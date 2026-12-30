import '../../../core/certificates/certificate_design.dart';
import '../../../core/certificates/certificate_view.dart';

/// How far a learner is from the certificate of a course.
typedef CertificateProgress = ({int passed, int total});

/// A certificate in the user's own list.
class CertificateSummary {
  const CertificateSummary({
    required this.courseId,
    required this.courseTitle,
    required this.isArabic,
    required this.date,
  });

  final String courseId;
  final String courseTitle;
  final bool isArabic;
  final DateTime date;
}

/// A certificate the user has, with everything written on it.
class Certificate {
  const Certificate({
    required this.design,
    required this.text,
    required this.code,
  });

  static const minName = 2;
  static const maxName = 60;

  final CertificateDesign design;
  final CertificateText text;

  /// Whoever has it can check that the certificate is real.
  final String code;
}

/// What the server knows about the certificate with a code.
typedef CheckedCertificate = CertificateText;

/// For example ABCD-EF01-2345.
String certificateCodeText(String code) => [
  for (var i = 0; i < code.length; i += 4)
    code.substring(i, i + 4 > code.length ? code.length : i + 4),
].join('-');
