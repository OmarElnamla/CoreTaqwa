import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../../../core/config/env.dart';
import '../../../core/errors/app_failure.dart';

final googleAccountsProvider = Provider<GoogleAccounts>(
  (ref) => DeviceGoogleAccounts(),
);

/// Google's signed statement about who the user is.
class GoogleToken {
  const GoogleToken({required this.idToken, required this.nonce});

  final String idToken;

  /// A random value inside the token. It proves that this app asked for it.
  final String nonce;

  /// Google's permanent ID of the account. Only for comparing accounts on the
  /// phone. The server checks the signature.
  String? get subject {
    try {
      final payload = base64Url.normalize(idToken.split('.')[1]);
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(payload)),
      ) as Map<String, dynamic>;
      return claims['sub'] as String?;
    } on Object {
      return null;
    }
  }
}

/// The Google accounts on this phone.
abstract interface class GoogleAccounts {
  /// False when the app was built without a Google client ID.
  bool get isAvailable;

  /// Lets the user choose an account. Null when they closed the dialog.
  Future<GoogleToken?> choose();

  /// Asks again next time. [revoke] also removes the app from the account.
  Future<void> forget({bool revoke = false});
}

/// The only class that uses the `google_sign_in` package.
class DeviceGoogleAccounts implements GoogleAccounts {
  Future<String>? _nonce;

  // iOS needs its own client ID, and Apple then also requires "Sign in with
  // Apple". Both belong to the iOS release.
  @override
  bool get isAvailable =>
      Env.googleWebClientId.isNotEmpty &&
      defaultTargetPlatform == TargetPlatform.android;

  @override
  Future<GoogleToken?> choose() async {
    try {
      final nonce = await _ready();
      final account = await GoogleSignIn.instance.authenticate();
      final idToken = account.authentication.idToken;
      if (idToken == null) throw _failed;
      return GoogleToken(idToken: idToken, nonce: nonce);
    } on GoogleSignInException catch (error) {
      // Google also reports a wrong client ID or signing key as "canceled".
      if (kDebugMode) debugPrint('Google sign-in: ${error.code.name}');
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw _failed;
    }
  }

  @override
  Future<void> forget({bool revoke = false}) async {
    if (!isAvailable) return;
    try {
      await _ready();
      final google = GoogleSignIn.instance;
      await (revoke ? google.disconnect() : google.signOut());
    } on Object {
      // The app's own session is already gone, which is what counts.
    }
  }

  static const _failed = ValidationFailure(ValidationReason.googleFailed);

  /// Google's package must be prepared exactly once.
  Future<String> _ready() => _nonce ??= _initialize();

  Future<String> _initialize() async {
    final random = Random.secure();
    final nonce = base64Url.encode([
      for (var i = 0; i < 32; i++) random.nextInt(256),
    ]);
    try {
      await GoogleSignIn.instance.initialize(
        serverClientId: Env.googleWebClientId,
        // Google signs the hash, and Supabase compares it with the value.
        nonce: sha256.convert(utf8.encode(nonce)).toString(),
      );
    } on Object {
      _nonce = null;
      rethrow;
    }
    return nonce;
  }
}
