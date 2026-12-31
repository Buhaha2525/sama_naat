import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../tontines/ma_tontine.dart';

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

/// Vrai si [e] veut dire « le serveur n'est pas joignable ».
bool estHorsLigne(Exception e) =>
    e is SocketException || e is TimeoutException || e is http.ClientException;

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

/// Un membre, vu par le gérant.
class Membre {
  const Membre({
    required this.id,
    required this.prenom,
    this.numeroFin,
    this.aUnePhoto = false,
    this.entre = false,
    this.moi = false,
    this.role = Role.membre,
  });

  factory Membre.fromJson(Map<String, Object?> json) => Membre(
    id: json['id']! as String,
    prenom: json['prenom'] as String? ?? '',
    numeroFin: json['numero_fin'] as String?,
    aUnePhoto: json['photo'] == true,
    entre: json['entre'] == true,
    moi: json['moi'] == true,
    role: Role.principal([
      ...(json['roles'] as List<Object?>? ?? const []).whereType<String>(),
    ]),
  );

  final String id;
  final String prenom;
  final String? numeroFin;
  final bool aUnePhoto;

  /// L'application est ouverte sur un téléphone de ce membre.
  final bool entre;
  final bool moi;
  final Role role;

  Membre bloque() => Membre(
    id: id,
    prenom: prenom,
    numeroFin: numeroFin,
    aUnePhoto: aUnePhoto,
    moi: moi,
    role: role,
  );
}

typedef Invitation = ({String jeton, String? code, Duration duree});

class Api {
  Api({http.Client? client, String adresse = adresseApi})
    : _client = client ?? http.Client(),
      _racine = Uri.parse(adresse);

  static const _delai = Duration(seconds: 15);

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
  Future<Uint8List> mediaDeLaFiche(String entree, String lequel) =>
      _fichier('/v1/entree/$lequel', entree);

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

  /// Tontines de la personne, avec ses rôles. Échoue avec 401 si le téléphone a
  /// été bloqué.
  Future<List<MaTontine>> mesTontines(String session) async =>
      MaTontine.liste((await _get('/v1/moi', porteur: session))['tontines']);

  /// Ce que la personne donne et reçoit, par catégorie.
  Future<List<Map<String, Object?>>> participation(
    String session,
    String tontine,
  ) async =>
      ((await _get(
                '/v1/tontines/$tontine/participation',
                porteur: session,
              ))['categories']!
              as List<Object?>)
          .cast<Map<String, Object?>>();

  /// Personnes que le gérant connaît par ses autres tontines.
  Future<List<Membre>> connaissances(String session) async => [
    for (final p
        in (await _get('/v1/connaissances', porteur: session))['personnes']!
            as List<Object?>)
      Membre.fromJson(p! as Map<String, Object?>),
  ];

  /// Renvoie l'état de la tontine créée : `active` ou `draft`. La même demande
  /// peut être renvoyée sans créer une deuxième tontine.
  Future<String> creerTontine(
    String session,
    Map<String, Object?> tontine,
  ) async =>
      (await _post(
            '/v1/tontines',
            tontine,
            porteur: session,
            // Les noms dits à la voix peuvent être longs à envoyer.
            delai: const Duration(seconds: 60),
          ))['etat']!
          as String;

  Future<Map<String, Object?>> regles(String session, String tontine) =>
      _get('/v1/tontines/$tontine/regles', porteur: session);

  /// Un nom ou une règle dits à la voix.
  Future<Uint8List> sonDeLaTontine(
    String session,
    String tontine,
    String son,
  ) => _fichier('/v1/tontines/$tontine/sons/$son', session);

  /// [etat] vaut `active`, `suspended` ou `finished`.
  Future<void> changerEtat(String session, String tontine, String etat) =>
      _post('/v1/tontines/$tontine/etat', {'etat': etat}, porteur: session);

  Future<List<Membre>> membres(String session, String tontine) async => [
    for (final m
        in (await _get(
              '/v1/tontines/$tontine/membres',
              porteur: session,
            ))['membres']!
            as List<Object?>)
      Membre.fromJson(m! as Map<String, Object?>),
  ];

  Future<Uint8List> photoDuMembre(String session, String membre) =>
      _fichier('/v1/membres/$membre/photo', session);

  /// Crée un QR code et annule le précédent.
  Future<Invitation> inviter(String session, String membre) async {
    final json = await _post(
      '/v1/membres/$membre/invitation',
      const {},
      porteur: session,
    );
    return (
      jeton: json['jeton']! as String,
      code: json['code'] as String?,
      duree: Duration(seconds: json['duree_s']! as int),
    );
  }

  /// `attente`, `scannee`, `entree` ou `perimee`.
  Future<String> etatInvitation(String session, String membre) async =>
      (await _get('/v1/membres/$membre/invitation', porteur: session))['etat']!
          as String;

  /// Ferme l'application sur les téléphones de ce membre.
  Future<void> bloquerMembre(String session, String membre) =>
      _post('/v1/membres/$membre/blocage', const {}, porteur: session);

  Future<void> bloquerCeTelephone(String session) =>
      _post('/v1/moi/blocage', const {}, porteur: session);

  Future<Uint8List> _fichier(String chemin, String porteur) async {
    final r = await _demander('GET', chemin, porteur: porteur);
    if (r.statusCode != 200) throw _refus(r);
    return r.bodyBytes;
  }

  Future<Map<String, Object?>> _get(String chemin, {String? porteur}) async =>
      _json(await _demander('GET', chemin, porteur: porteur));

  Future<Map<String, Object?>> _post(
    String chemin,
    Map<String, Object?> corps, {
    String? porteur,
    Duration delai = _delai,
  }) async => _json(
    await _demander(
      'POST',
      chemin,
      porteur: porteur,
      corps: corps,
      delai: delai,
    ),
  );

  Future<http.Response> _demander(
    String methode,
    String chemin, {
    String? porteur,
    Map<String, Object?>? corps,
    Duration delai = _delai,
  }) {
    final demande = http.Request(methode, _racine.resolve(chemin));
    if (porteur != null) demande.headers['Authorization'] = 'Bearer $porteur';
    if (corps != null) {
      demande.headers['Content-Type'] = 'application/json; charset=utf-8';
      demande.body = jsonEncode(corps);
    }
    return _client.send(demande).then(http.Response.fromStream).timeout(delai);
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
