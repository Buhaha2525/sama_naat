import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Coffre du téléphone : Keystore sur Android, trousseau sur iPhone.
abstract interface class Coffre {
  Future<String?> lire(String nom);
  Future<void> ecrire(String nom, String valeur);
  Future<void> effacer(String nom);
}

class CoffreDuTelephone implements Coffre {
  const CoffreDuTelephone();

  static const _stockage = FlutterSecureStorage(
    // Une erreur de lecture doit remonter. Effacer la clé rendrait illisibles
    // les encaissements pas encore envoyés.
    aOptions: AndroidOptions(resetOnError: false),
    // Lisible téléphone verrouillé (rappels), mais jamais copiée ailleurs.
    iOptions: IOSOptions(
      accessibility: KeychainAccessibility.first_unlock_this_device,
    ),
  );

  @override
  Future<String?> lire(String nom) => _stockage.read(key: nom);

  @override
  Future<void> ecrire(String nom, String valeur) =>
      _stockage.write(key: nom, value: valeur);

  @override
  Future<void> effacer(String nom) => _stockage.delete(key: nom);
}

const _nomCle = 'cle_base_locale_v1';

/// Clé de 256 bits en hexadécimal. [nouvelle] vaut vrai si elle vient d'être créée.
typedef CleBase = ({String hex, bool nouvelle});

Future<CleBase> lireOuCreerCle(Coffre coffre) async {
  final connue = await coffre.lire(_nomCle);
  if (connue != null) return (hex: connue, nouvelle: false);

  final alea = Random.secure();
  final hex = List.generate(
    32,
    (_) => alea.nextInt(256).toRadixString(16).padLeft(2, '0'),
  ).join();
  await coffre.ecrire(_nomCle, hex);
  return (hex: hex, nouvelle: true);
}
