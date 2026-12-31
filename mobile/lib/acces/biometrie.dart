import 'package:flutter/foundation.dart';
import 'package:local_auth/local_auth.dart';
import 'package:local_auth_android/local_auth_android.dart';

/// Empreinte ou visage. Le contrôle reste dans le téléphone : l'application ne
/// reçoit que oui ou non.
abstract interface class Biometrie {
  Future<bool> disponible();
  Future<bool> verifier();
}

class BiometrieDuTelephone implements Biometrie {
  final _auth = LocalAuthentication();

  @override
  Future<bool> disponible() async {
    try {
      return (await _auth.getAvailableBiometrics()).isNotEmpty;
    } catch (e) {
      debugPrint('biométrie : $e');
      return false;
    }
  }

  @override
  Future<bool> verifier() async {
    try {
      return await _auth.authenticate(
        localizedReason: 'Ouvrir votre tontine',
        biometricOnly: true,
        authMessages: const [
          AndroidAuthMessages(
            signInTitle: 'Ouvrir votre tontine',
            signInHint: '',
            cancelButton: 'Code secret',
          ),
        ],
      );
    } on LocalAuthException catch (e) {
      // Annulé, ou trop d'essais : le code secret reste possible.
      debugPrint('biométrie : ${e.code}');
      return false;
    }
  }
}
