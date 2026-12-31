import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../acces/acces.dart';
import '../acces/biometrie.dart';
import '../base/base_locale.dart';
import '../creation/creation.dart';
import '../gestion/gestion.dart';
import '../participation/participation.dart';
import '../regles/regles.dart';
import '../reseau/api.dart';
import '../tontines/ma_tontine.dart';
import '../voix/messages.dart';
import '../voix/micro.dart';
import '../voix/voix.dart';
import 'lecteur_sms.dart';

enum Etape {
  langue,
  scanner,
  codeGerant,
  numero,
  codeSms,
  cestToi,
  consentement,
  choisirSecret,
  repeterSecret,
  ouvrir,
  accueil,

  /// « Mes tontines », classées par rôle.
  mesTontines,

  /// Les membres d'une tontine : voir [Entree.gestion].
  gestion,

  /// « Ma participation » : voir [Entree.participation].
  participation,

  /// « Nouvelle tontine » : voir [Entree.creation].
  creation,

  /// « Règles de la tontine » : voir [Entree.regles].
  regles,

  /// Refus : seul un nouveau QR code permet de continuer.
  arret,
}

/// Début du QR code montré par le gérant. Une carte de membre ou un code Wave
/// commencent autrement.
const prefixeQr = 'tontine:entree:';

/// À changer dès que le texte de [Message.consentement] change : le serveur
/// garde ainsi ce que la personne a entendu.
const versionConsentement = '2027-01';

/// Conduit une personne du choix de la langue jusqu'à l'accueil. Les écrans ne
/// font qu'afficher [etape] et [erreur].
class Entree extends ChangeNotifier {
  Entree({
    required this.base,
    required this.api,
    required this.acces,
    required this.voix,
    required this.micro,
    required this.biometrie,
    required this.lecteurSms,
    String? plateforme,
  }) : _plateforme = plateforme ?? (Platform.isIOS ? 'ios' : 'android');

  final BaseLocale base;
  final Api api;
  final Acces acces;
  final Voix voix;
  final Micro micro;
  final Biometrie biometrie;
  final LecteurSms lecteurSms;
  final String _plateforme;

  Etape etape = Etape.langue;

  /// Dernier refus à montrer sur l'écran en cours.
  Message? erreur;

  /// Pourquoi on s'est arrêté, quand [etape] vaut [Etape.arret].
  Message motifArret = Message.codeExpire;

  /// Une demande est en route : les boutons attendent.
  bool occupe = false;

  String langue = 'fr';
  String? numeroFin;
  Fiche fiche = const Fiche();
  Uint8List? photo;
  bool biometriePossible = false;

  /// Gardées sur le téléphone : l'accueil et le rôle s'affichent sans Internet.
  List<MaTontine> tontines = const [];

  /// Tontine de l'accueil. Le rôle montré est toujours celui dans cette tontine.
  MaTontine? get tontine =>
      tontines.where((t) => t.id == _tontineOuverte).firstOrNull;
  String? _tontineOuverte;

  /// Sa photo dans la tontine ouverte, sinon celle vue à l'entrée.
  Uint8List? get maPhoto => _photos[tontine?.membre] ?? photo;
  final _photos = <String, Uint8List>{};

  /// Présent pendant [Etape.gestion] seulement.
  Gestion? gestion;

  /// Présent pendant [Etape.participation] seulement.
  MaParticipation? participation;

  /// Présent pendant [Etape.creation] seulement.
  Creation? creation;

  /// Présent pendant [Etape.regles] seulement.
  ReglesTontine? regles;

  Uint8List? _prenomDit;
  String? _entree;
  String? _secret;
  int? _reste;
  String? _dernierQr;
  DateTime _dernierQrLe = DateTime(0);
  var _ferme = false;

  bool get surIphone => _plateforme == 'ios';

  Message get message =>
      erreur ??
      switch (etape) {
        Etape.langue => Message.langue,
        Etape.scanner => Message.scanner,
        Etape.codeGerant => Message.codeGerant,
        Etape.numero => Message.numero,
        Etape.codeSms => Message.codeSms,
        Etape.cestToi => Message.cestToi,
        Etape.consentement => Message.consentement,
        Etape.choisirSecret => Message.choisirSecret,
        Etape.repeterSecret => Message.repeterSecret,
        Etape.ouvrir =>
          biometriePossible ? Message.ouvrir : Message.ouvrirSecret,
        Etape.mesTontines => Message.mesTontines,
        Etape.accueil ||
        Etape.gestion ||
        Etape.creation ||
        Etape.regles ||
        Etape.participation => tontine?.role.message ?? Message.bienvenue,
        Etape.arret => motifArret,
      };

  Map<String, String> get valeurs => {
    'prenom': ?(tontine?.prenom ?? fiche.prenom),
    'tontine': _nomDeLaTontine,
    'reste': '${_reste ?? ''}',
  };

  String get _nomDeLaTontine {
    // Un nom peut n'être qu'enregistré à la voix.
    final nom = tontine?.nom ?? fiche.tontine ?? '';
    return nom.isEmpty ? 'la tontine' : nom;
  }

  /// L'application est déverrouillée.
  bool get deverrouillee => switch (etape) {
    Etape.accueil ||
    Etape.mesTontines ||
    Etape.gestion ||
    Etape.creation ||
    Etape.regles ||
    Etape.participation => true,
    _ => false,
  };

  /// Redit le message de l'écran.
  Future<void> ecouter() => voix.dire(
    message,
    langue: langue,
    valeurs: valeurs,
    avant: etape == Etape.cestToi && erreur == null ? _prenomDit : null,
  );

  @override
  void dispose() {
    _ferme = true;
    gestion?.dispose();
    participation?.dispose();
    creation?.dispose();
    regles?.dispose();
    unawaited(lecteurSms.arreter());
    unawaited(voix.taire());
    super.dispose();
  }

  void _changer() {
    if (!_ferme) notifyListeners();
  }

  /// Ferme l'écran en cours, avec ce qu'il attendait du serveur.
  void _changerEtape(Etape suivante) {
    gestion?.dispose();
    gestion = null;
    participation?.dispose();
    participation = null;
    creation?.dispose();
    creation = null;
    regles?.dispose();
    regles = null;
    etape = suivante;
    erreur = null;
  }

  void _aller(Etape suivante) {
    if (_ferme) return;
    _changerEtape(suivante);
    _changer();
    unawaited(ecouter());
  }

  void _signaler(Message refus) {
    if (_ferme) return;
    erreur = refus;
    _changer();
    unawaited(ecouter());
  }

  void _arreter(Message motif) {
    motifArret = motif;
    _entree = null;
    unawaited(lecteurSms.arreter());
    _aller(Etape.arret);
  }

  /// Une demande à la fois. Un refus du serveur devient une image et une voix.
  Future<void> _demander(Future<void> Function() action) async {
    if (occupe) return;
    occupe = true;
    _changer();
    try {
      await action();
    } on ErreurApi catch (e) {
      debugPrint('$e');
      _reste = e.reste;
      _refuser(e.code);
    } on Exception catch (e) {
      debugPrint('$e');
      _signaler(estHorsLigne(e) ? Message.pasInternet : Message.panne);
    } finally {
      occupe = false;
      _changer();
    }
  }

  void _refuser(String code) => switch (code) {
    'code_faux' => _signaler(Message.codeFaux),
    'numero_invalide' => _signaler(Message.numeroInvalide),
    'sms_trop_tot' => _signaler(Message.attendreSms),
    'sms_non_envoye' => _signaler(Message.smsNonEnvoye),
    'invitation_utilisee' => _arreter(Message.codeUtilise),
    'invitation_inconnue' ||
    'invitation_expiree' ||
    'entree_inconnue' ||
    'sms_trop_nombreux' ||
    'introuvable' => _arreter(Message.codeExpire),
    'acces_bloque' => _arreter(Message.accesBloque),
    'compte_bloque' => _arreter(Message.telephoneFerme),
    'deja_membre' => _arreter(Message.dejaMembre),
    _ => _signaler(Message.panne),
  };

  // ---- Ouverture de l'application ----

  Future<void> demarrer() async {
    langue = await base.lireReglage('langue') ?? 'fr';
    final profil = await base.lireReglage('profil');
    if (profil != null) {
      fiche = Fiche.fromJson(jsonDecode(profil) as Map<String, Object?>);
    }
    if (await base.lireReglage('tontines') case final texte?) {
      tontines = MaTontine.liste(jsonDecode(texte));
    }
    _tontineOuverte = await base.lireReglage('tontine_ouverte');
    unawaited(_prevenirDuBlocage());
    if (await acces.session() == null) return _aller(Etape.langue);
    // L'application a pu être coupée avant le choix du code secret.
    if (!await acces.aUnSecret()) return _aller(Etape.choisirSecret);
    await verrouiller();
  }

  /// Demande de nouveau l'empreinte ou le code secret.
  Future<void> verrouiller() async {
    biometriePossible = await biometrie.disponible();
    _aller(Etape.ouvrir);
    unawaited(_verifierSession());
    if (biometriePossible) unawaited(ouvrirParBiometrie());
  }

  Future<void> ouvrirParBiometrie() async {
    if (etape != Etape.ouvrir) return;
    if (await biometrie.verifier() && etape == Etape.ouvrir) _ouvrirAccueil();
  }

  Future<void> ouvrirParSecret(String code) => _demander(() async {
    _reste = await acces.essayerSecret(code);
    if (_reste == null) return _ouvrirAccueil();
    if (_reste! > 0) return _signaler(Message.codeFaux);
    _arreter(Message.accesBloque);
    unawaited(_prevenirDuBlocage());
  });

  /// Le serveur apprend un blocage dès qu'il y a de l'Internet.
  Future<void> _prevenirDuBlocage() async {
    final session = await acces.sessionAFermer();
    if (session == null) return;
    try {
      await api.bloquerCeTelephone(session);
    } on ErreurApi catch (e) {
      if (e.statut != 401) return; // 401 : déjà fermée.
    } on Exception catch (e) {
      debugPrint('blocage à renvoyer : $e');
      return;
    }
    await acces.fermeeSurLeServeur();
  }

  /// Un téléphone déclaré perdu se ferme dès qu'il joint le serveur. Sans
  /// Internet, l'application reste ouverte.
  Future<void> _verifierSession() async {
    final session = await acces.session();
    if (session == null) return;
    try {
      final recues = await api.mesTontines(session);
      if (_ferme || await acces.session() != session) return;
      final avant = tontine;
      tontines = recues;
      await base.ecrireReglage('tontines', jsonEncode(recues));
      if (_ferme) return;
      // Un rôle donné ou retiré change l'accueil tout de suite.
      final change = tontine == null || tontine!.role != avant?.role;
      if (deverrouillee &&
          etape != Etape.mesTontines &&
          etape != Etape.creation &&
          change) {
        if (tontines.isNotEmpty || avant != null) {
          _ouvrirAccueil(muet: avant == null);
        }
      }
      _changer();
      unawaited(_chargerMaPhoto(session));
    } on ErreurApi catch (e) {
      if (e.statut != 401 || !e.code.startsWith('session_')) return;
      await _fermerSession(session);
    } on Exception catch (e) {
      debugPrint('session non vérifiée : $e');
    }
  }

  Future<void> _fermerSession(String session) async {
    // La personne a pu entrer de nouveau pendant la demande.
    if (await acces.session() != session) return;
    await acces.fermer();
    _arreter(Message.telephoneFerme);
  }

  // ---- Tontines ----

  /// Ouvre la dernière tontine vue, ou la seule. Sinon, la personne choisit.
  /// Avec [muet], l'accueil ne coupe pas la voix qui souhaite la bienvenue.
  void _ouvrirAccueil({bool muet = false}) {
    if (tontine == null && tontines.length == 1) {
      _tontineOuverte = tontines.single.id;
    }
    if (tontine == null && tontines.isNotEmpty) {
      return _aller(Etape.mesTontines);
    }
    if (!muet) return _aller(Etape.accueil);
    _changerEtape(Etape.accueil);
    _changer();
  }

  /// En touchant sa photo.
  void voirMesTontines() {
    if (etape != Etape.accueil || tontines.isEmpty) return;
    _aller(Etape.mesTontines);
    unawaited(_verifierSession());
  }

  Future<void> ouvrirTontine(MaTontine choisie) async {
    if (etape != Etape.mesTontines) return;
    _tontineOuverte = choisie.id;
    revenirAccueil();
    await base.ecrireReglage('tontine_ouverte', choisie.id);
  }

  void revenirAccueil() {
    _ouvrirAccueil();
    unawaited(_verifierSession());
  }

  /// Une photo absente laisse la silhouette.
  Future<void> _chargerMaPhoto(String session) async {
    final t = tontine;
    final membre = t?.membre;
    if (membre == null || !t!.aUnePhoto || _photos.containsKey(membre)) return;
    try {
      _photos[membre] = await api.photoDuMembre(session, membre);
      _changer();
    } on Exception catch (e) {
      debugPrint('photo : $e');
    }
  }

  Future<void> _dire(
    Message message,
    Map<String, String> valeurs, {
    Uint8List? avant,
  }) => voix.dire(message, langue: langue, valeurs: valeurs, avant: avant);

  /// Les membres : le gérant invite, ou bloque un téléphone perdu.
  Future<void> ouvrirGestion() async {
    final session = await acces.session();
    final t = tontine;
    if (_ferme || session == null || t == null || !deverrouillee) return;
    _changerEtape(Etape.gestion);
    final ouverte = gestion = Gestion(
      api: api,
      session: session,
      tontine: t,
      dire: _dire,
      quitter: revenirAccueil,
      sessionFermee: () => _fermerSession(session),
      ouvrirMaParticipation: () => ouvrirParticipation(retour: ouvrirGestion),
    );
    _changer();
    await ouverte.charger();
  }

  /// Sa cotisation, son tour et ses paiements, gérant compris.
  Future<void> ouvrirParticipation({VoidCallback? retour}) async {
    final session = await acces.session();
    final t = tontine;
    if (_ferme || session == null || t == null || !deverrouillee) return;
    _changerEtape(Etape.participation);
    final ouverte = participation = MaParticipation(
      api: api,
      session: session,
      tontine: t,
      dire: _dire,
      quitter: retour ?? revenirAccueil,
      sessionFermee: () => _fermerSession(session),
    );
    _changer();
    await ouverte.charger();
  }

  /// Une nouvelle tontine, dont la personne devient le gérant.
  Future<void> ouvrirCreation() async {
    final session = await acces.session();
    final commencee = await base.lireReglage('nouvelle_tontine');
    if (_ferme || session == null || !deverrouillee) return;
    if (etape == Etape.creation) return;
    _changerEtape(Etape.creation);
    creation = Creation(
      api: api,
      session: session,
      dire: _dire,
      voix: voix,
      micro: micro,
      commencee: commencee,
      garder: (json) => base.ecrireReglage('nouvelle_tontine', json),
      quitter: () =>
          _aller(tontines.isEmpty ? Etape.accueil : Etape.mesTontines),
      terminer: _ouvrirNouvelle,
      sessionFermee: () => _fermerSession(session),
    )..ouvrir();
    _changer();
  }

  Future<void> _ouvrirNouvelle(String id) async {
    _tontineOuverte = id;
    await base.ecrireReglage('tontine_ouverte', id);
    await _verifierSession();
    if (!_ferme && etape == Etape.creation) _ouvrirAccueil();
  }

  /// Le type, la durée et qui les a choisis, pour tous les membres.
  Future<void> ouvrirRegles() async {
    final session = await acces.session();
    final t = tontine;
    if (_ferme || session == null || t == null || !deverrouillee) return;
    _changerEtape(Etape.regles);
    final ouvertes = regles = ReglesTontine(
      api: api,
      session: session,
      tontine: t,
      dire: _dire,
      voix: voix,
      quitter: revenirAccueil,
      sessionFermee: () => _fermerSession(session),
    );
    _changer();
    await ouvertes.charger();
  }

  // ---- Entrée ----

  Future<void> choisirLangue(String choix) async {
    langue = choix;
    await base.ecrireReglage('langue', choix);
    _aller(Etape.scanner);
  }

  void changerDeLangue() {
    if (!occupe) _aller(Etape.langue);
  }

  void revenirAuScanner() {
    if (!occupe) _aller(Etape.scanner);
  }

  void taperCodeGerant() => _aller(Etape.codeGerant);

  Future<void> qrLu(String texte) async {
    // La caméra relit le même QR code plusieurs fois par seconde.
    final maintenant = DateTime.now();
    if (etape != Etape.scanner ||
        occupe ||
        (texte == _dernierQr &&
            maintenant.difference(_dernierQrLe) < const Duration(seconds: 6))) {
      return;
    }
    _dernierQr = texte;
    _dernierQrLe = maintenant;
    if (!texte.startsWith(prefixeQr)) return _signaler(Message.mauvaisQr);
    await _ouvrir(jeton: texte.substring(prefixeQr.length));
  }

  Future<void> codeGerant(String code) => _ouvrir(code: code);

  Future<void> _ouvrir({String? jeton, String? code}) => _demander(() async {
    final o = await api.ouvrirEntree(
      await acces.installation(),
      jeton: jeton,
      code: code,
    );
    _entree = o.entree;
    numeroFin = o.numeroFin;
    if (numeroFin == null) return _aller(Etape.numero);
    // L'écran du code s'affiche même si le SMS échoue : il a « Renvoyer ».
    _aller(Etape.codeSms);
    await _envoyerSms();
  });

  Future<void> donnerNumero(String chiffres) => _demander(() async {
    // Numéro mobile du Sénégal, le seul cas prévu en version 1.
    if (!RegExp(r'^7\d{8}$').hasMatch(chiffres)) {
      return _signaler(Message.numeroInvalide);
    }
    await _envoyerSms(numero: '+221$chiffres');
    _aller(Etape.codeSms);
  });

  Future<void> renvoyerSms() => numeroFin == null
      ? Future.value()
      : _demander(() async {
          await _envoyerSms(numero: _numero);
          _aller(Etape.codeSms);
        });

  String? _numero;

  Future<void> _envoyerSms({String? numero}) async {
    _numero = numero;
    // Écouter avant de demander : le SMS peut arriver très vite.
    unawaited(_lireSms());
    numeroFin = await api.envoyerSms(_entree!, numero: numero);
  }

  Future<void> _lireSms() async {
    final code = await lecteurSms.attendre();
    if (code == null || _ferme) return;
    // Le SMS peut arriver avant la réponse du serveur.
    while (occupe && !_ferme) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (etape == Etape.codeSms) await codeSms(code);
  }

  Future<void> codeSms(String code) => _demander(() async {
    fiche = await api.verifierSms(_entree!, code);
    unawaited(lecteurSms.arreter());
    photo = fiche.aUnePhoto ? await _media('photo') : null;
    _prenomDit = fiche.aUnPrenomDit ? await _media('prenom') : null;
    _aller(Etape.cestToi);
  });

  /// Une photo qui ne se charge pas n'empêche pas d'entrer.
  Future<Uint8List?> _media(String lequel) async {
    try {
      return await api.mediaDeLaFiche(_entree!, lequel);
    } on Exception catch (e) {
      debugPrint('$lequel : $e');
      return null;
    }
  }

  void cestMoi() => _aller(Etape.consentement);

  Future<void> pasMoi() => _demander(() async {
    await _finir('pas_moi');
    _oublierFiche();
    _arreter(Message.pasMaFiche);
  });

  Future<void> repondreConsentement({required bool accepte}) =>
      _demander(() async {
        final session = await _finir(accepte ? 'accepte' : 'refuse');
        if (!accepte) {
          _oublierFiche();
          return _arreter(Message.consentementRefuse);
        }
        await acces.ouvrirSession(session);
        await base.ecrireReglage(
          'profil',
          jsonEncode({'prenom': fiche.prenom, 'tontine': fiche.tontine}),
        );
        // Une autre personne a pu utiliser ce téléphone.
        tontines = const [];
        _tontineOuverte = null;
        _photos.clear();
        await base.ecrireReglage('tontines', '[]');
        await base.ecrireReglage('tontine_ouverte', '');
        await base.ecrireReglage('nouvelle_tontine', '');
        _entree = null;
        _aller(Etape.choisirSecret);
      });

  void _oublierFiche() {
    fiche = const Fiche();
    photo = null;
    _prenomDit = null;
  }

  Future<String> _finir(String reponse) => api.finirEntree(
    _entree!,
    reponse: reponse,
    langue: langue,
    plateforme: _plateforme,
    texteVersion: versionConsentement,
  );

  void choisirSecret(String code) {
    _secret = code;
    _aller(Etape.repeterSecret);
  }

  Future<void> repeterSecret(String code) => _demander(() async {
    if (code != _secret) {
      _secret = null;
      _aller(Etape.choisirSecret);
      return _signaler(Message.secretDifferent);
    }
    _secret = null;
    await acces.definirSecret(code);
    _aller(Etape.accueil);
    unawaited(_verifierSession());
  });
}
