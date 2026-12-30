import 'dart:convert';

import 'package:http/http.dart' as http;

/// Adresse du serveur, fixée à la compilation :
/// `--dart-define=API_URL=https://...`. Par défaut, le Mac vu depuis
/// l'émulateur Android.
const adresseApi = String.fromEnvironment(
  'API_URL',
  defaultValue: 'http://10.0.2.2:8080',
);

class EtatServeur {
  const EtatServeur({required this.version, required this.heureUtc});

  factory EtatServeur.fromJson(Map<String, Object?> json) => EtatServeur(
    version: json['version']! as String,
    heureUtc: DateTime.parse(json['heure_utc']! as String).toUtc(),
  );

  final String version;
  final DateTime heureUtc;
}

/// Refus du serveur. [code] est stable et se traduit en image et en voix.
class ErreurApi implements Exception {
  const ErreurApi(this.statut, this.code);

  final int statut;
  final String code;

  @override
  String toString() => 'ErreurApi($statut, $code)';
}

class Api {
  Api({http.Client? client, String adresse = adresseApi})
    : _client = client ?? http.Client(),
      _racine = Uri.parse(adresse);

  final http.Client _client;
  final Uri _racine;

  Future<EtatServeur> etat() async =>
      EtatServeur.fromJson(await _get('/v1/etat'));

  Future<Map<String, Object?>> _get(String chemin) async {
    final reponse = await _client
        .get(_racine.resolve(chemin))
        .timeout(const Duration(seconds: 15));
    final corps = _lire(reponse);
    if (reponse.statusCode != 200) {
      throw ErreurApi(
        reponse.statusCode,
        corps?['code'] as String? ?? 'inconnu',
      );
    }
    if (corps == null) throw ErreurApi(reponse.statusCode, 'reponse_illisible');
    return corps;
  }

  /// Un portail Wi-Fi ou un proxy peut répondre autre chose que du JSON.
  static Map<String, Object?>? _lire(http.Response reponse) {
    try {
      final json = jsonDecode(utf8.decode(reponse.bodyBytes));
      return json is Map<String, Object?> ? json : null;
    } on FormatException {
      return null;
    }
  }
}
