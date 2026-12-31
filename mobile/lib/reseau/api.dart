import 'dart:convert';
import 'dart:typed_data';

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
  const ErreurApi(this.statut, this.code, {this.reste});

  final int statut;
  final String code;

  /// Essais encore permis après un code faux.
  final int? reste;

  @override
  String toString() => 'ErreurApi($statut, $code)';
}

typedef Ouverture = ({String entree, String? numeroFin});

/// Ce que montre l'écran « C'est toi ? ».
class Fiche {
  const Fiche({
    this.prenom,
    this.tontine,
    this.responsable,
    this.aUnePhoto = false,
    this.aUnPrenomDit = false,
  });

  factory Fiche.fromJson(Map<String, Object?> json) => Fiche(
    prenom: json['prenom'] as String?,
    tontine: json['tontine'] as String?,
    responsable: json['responsable'] as String?,
    aUnePhoto: json['photo'] == true,
    aUnPrenomDit: json['prenom_audio'] == true,
  );

  final String? prenom;
  final String? tontine;
  final String? responsable;
  final bool aUnePhoto;
  final bool aUnPrenomDit;
}

class Api {
  Api({http.Client? client, String adresse = adresseApi})
    : _client = client ?? http.Client(),
      _racine = Uri.parse(adresse);

  final http.Client _client;
  final Uri _racine;

  Future<EtatServeur> etat() async =>
      EtatServeur.fromJson(await _get('/v1/etat'));

  /// Échange un QR code, ou un code de 6 chiffres, contre une entrée.
  Future<Ouverture> ouvrirEntree(
    String installation, {
    String? jeton,
    String? code,
  }) async {
    final json = await _post('/v1/entree', {
      'installation': installation,
      'jeton': ?jeton,
      'code': ?code,
    });
    return (
      entree: json['entree']! as String,
      numeroFin: json['numero_fin'] as String?,
    );
  }

  /// Fait envoyer le code. [numero] ne sert que si la fiche n'en a pas.
  /// Renvoie la fin du numéro qui reçoit le SMS.
  Future<String> envoyerSms(String entree, {String? numero}) async =>
      (await _post('/v1/entree/sms', {
            'numero': ?numero,
          }, porteur: entree))['numero_fin']!
          as String;

  Future<Fiche> verifierSms(String entree, String code) async => Fiche.fromJson(
    await _post('/v1/entree/code', {'code': code}, porteur: entree),
  );

  /// Photo ou prénom enregistré. [lequel] vaut `photo` ou `prenom`.
  Future<Uint8List> mediaDeLaFiche(String entree, String lequel) async {
    final r = await _demander('GET', '/v1/entree/$lequel', porteur: entree);
    if (r.statusCode != 200) throw _refus(r);
    return r.bodyBytes;
  }

  /// Envoie la réponse à « C'est toi ? » et au consentement. La session est
  /// vide sauf si [reponse] vaut `accepte`.
  Future<String> finirEntree(
    String entree, {
    required String reponse,
    required String langue,
    required String plateforme,
    required String texteVersion,
  }) async =>
      (await _post('/v1/entree/fin', {
            'reponse': reponse,
            'langue': langue,
            'plateforme': plateforme,
            'texte_version': texteVersion,
          }, porteur: entree))['session']!
          as String;

  /// Échoue avec 401 si le téléphone a été bloqué.
  Future<void> verifierSession(String session) =>
      _get('/v1/moi', porteur: session);

  Future<void> bloquerCeTelephone(String session) =>
      _post('/v1/moi/blocage', const {}, porteur: session);

  Future<Map<String, Object?>> _get(String chemin, {String? porteur}) async =>
      _json(await _demander('GET', chemin, porteur: porteur));

  Future<Map<String, Object?>> _post(
    String chemin,
    Map<String, Object?> corps, {
    String? porteur,
  }) async =>
      _json(await _demander('POST', chemin, porteur: porteur, corps: corps));

  Future<http.Response> _demander(
    String methode,
    String chemin, {
    String? porteur,
    Map<String, Object?>? corps,
  }) {
    final demande = http.Request(methode, _racine.resolve(chemin));
    if (porteur != null) demande.headers['Authorization'] = 'Bearer $porteur';
    if (corps != null) {
      demande.headers['Content-Type'] = 'application/json; charset=utf-8';
      demande.body = jsonEncode(corps);
    }
    return _client
        .send(demande)
        .then(http.Response.fromStream)
        .timeout(const Duration(seconds: 15));
  }

  static Map<String, Object?> _json(http.Response reponse) {
    if (reponse.statusCode ~/ 100 != 2) throw _refus(reponse);
    return _lire(reponse) ??
        (throw ErreurApi(reponse.statusCode, 'reponse_illisible'));
  }

  static ErreurApi _refus(http.Response reponse) {
    final corps = _lire(reponse);
    return ErreurApi(
      reponse.statusCode,
      corps?['code'] as String? ?? 'inconnu',
      reste: corps?['reste'] as int?,
    );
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
