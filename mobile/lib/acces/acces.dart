import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import '../base/cle_base.dart';

const essaisMax = 5;

/// Session et code secret, gardés dans le coffre du téléphone.
///
/// Le code secret ne part jamais au serveur : l'application s'ouvre donc sans
/// Internet. Quatre chiffres se devinent vite ; ce qui protège, c'est le coffre
/// et le blocage au cinquième code faux.
class Acces {
  const Acces(this._coffre);

  final Coffre _coffre;

  static const _installation = 'installation_v1';
  static const _session = 'session_v1';
  static const _sel = 'secret_sel_v1';
  static const _secret = 'secret_v1';
  static const _echecs = 'secret_echecs_v1';
  static const _aFermer = 'session_a_fermer_v1';

  /// Identifiant de cette installation, sans lien avec le téléphone lui-même.
  Future<String> installation() async {
    final connue = await _coffre.lire(_installation);
    if (connue != null) return connue;
    final id = const Uuid().v4();
    await _coffre.ecrire(_installation, id);
    return id;
  }

  Future<String?> session() => _coffre.lire(_session);

  /// Garde une nouvelle session. L'ancien code secret ne vaut plus.
  Future<void> ouvrirSession(String session) async {
    await _coffre.effacer(_secret);
    await _coffre.effacer(_echecs);
    await _coffre.effacer(_aFermer);
    await _coffre.ecrire(_session, session);
  }

  Future<bool> aUnSecret() async => await _coffre.lire(_secret) != null;

  Future<void> definirSecret(String code) async {
    final alea = Random.secure();
    final sel = base64Encode(List.generate(16, (_) => alea.nextInt(256)));
    await _coffre.ecrire(_sel, sel);
    await _coffre.ecrire(_echecs, '0');
    await _coffre.ecrire(_secret, _hacher(sel, code));
  }

  static String _hacher(String sel, String code) =>
      sha256.convert(utf8.encode('$sel:$code')).toString();

  /// Renvoie null si le code est bon, sinon le nombre d'essais qui restent.
  /// À zéro, la session est fermée.
  Future<int?> essayerSecret(String code) async {
    final secret = await _coffre.lire(_secret);
    if (secret == null) return 0;
    final echecs = int.tryParse(await _coffre.lire(_echecs) ?? '') ?? 0;
    // Compté avant de vérifier : couper l'application ne rend pas un essai.
    await _coffre.ecrire(_echecs, '${echecs + 1}');
    if (echecs < essaisMax) {
      final sel = await _coffre.lire(_sel) ?? '';
      if (_hacher(sel, code) == secret) {
        await _coffre.ecrire(_echecs, '0');
        return null;
      }
    }
    final reste = max(0, essaisMax - echecs - 1);
    if (reste == 0) await fermer(prevenir: true);
    return reste;
  }

  /// Oublie la session. Avec [prevenir], le serveur devra être averti.
  Future<void> fermer({bool prevenir = false}) async {
    final session = await _coffre.lire(_session);
    if (prevenir && session != null) await _coffre.ecrire(_aFermer, session);
    await _coffre.effacer(_session);
    await _coffre.effacer(_secret);
    await _coffre.effacer(_echecs);
  }

  /// Session fermée ici mais pas encore sur le serveur, par exemple hors ligne.
  Future<String?> sessionAFermer() => _coffre.lire(_aFermer);

  Future<void> fermeeSurLeServeur() => _coffre.effacer(_aFermer);
}
