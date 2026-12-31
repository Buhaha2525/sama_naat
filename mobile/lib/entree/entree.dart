import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../acces/acces.dart';
import '../acces/biometrie.dart';
import '../base/base_locale.dart';
import '../gestion/gestion.dart';
import '../reseau/api.dart';
import '../voix/messages.dart';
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

  /// Le gérant invite ou bloque un membre : voir [Entree.gestion].
  gestion,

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
    required this.biometrie,
    required this.lecteurSms,
    String? plateforme,
  }) : _plateforme = plateforme ?? (Platform.isIOS ? 'ios' : 'android');

  final BaseLocale base;
  final Api api;
  final Acces acces;
  final Voix voix;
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

  /// Tontines où cette personne peut inviter. Vide pour un simple membre.
  List<TontineGeree> gerees = const [];

  /// Présent pendant [Etape.gestion] seulement.
  Gestion? gestion;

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
        Etape.accueil || Etape.gestion => Message.bienvenue,
        Etape.arret => motifArret,
      };

  Map<String, String> get valeurs => {
    'prenom': ?fiche.prenom,
    'tontine': fiche.tontine ?? 'la tontine',
    'reste': '${_reste ?? ''}',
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
    unawaited(lecteurSms.arreter());
    unawaited(voix.taire());
    super.dispose();
  }

  void _changer() {
    if (!_ferme) notifyListeners();
  }

  void _aller(Etape suivante) {
    if (_ferme) return;
    gestion?.dispose();
    gestion = null;
    etape = suivante;
    erreur = null;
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
    if (await base.lireReglage('gerees') case final texte?) {
      gerees = TontineGeree.liste(jsonDecode(texte));
    }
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
    if (await biometrie.verifier() && etape == Etape.ouvrir) {
      _aller(Etape.accueil);
    }
  }

  Future<void> ouvrirParSecret(String code) => _demander(() async {
    _reste = await acces.essayerSecret(code);
    if (_reste == null) return _aller(Etape.accueil);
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
      final tontines = await api.tontinesGerees(session);
      if (_ferme || await acces.session() != session) return;
      gerees = tontines;
      await base.ecrireReglage('gerees', jsonEncode(tontines));
      _changer();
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

  /// Écrans du gérant : inviter un membre, ou bloquer un téléphone perdu.
  Future<void> ouvrirGestion() async {
    final session = await acces.session();
    if (_ferme || session == null || etape != Etape.accueil) return;
    etape = Etape.gestion;
    gestion = Gestion(
      api: api,
      session: session,
      tontines: gerees,
      dire: (message, valeurs) =>
          voix.dire(message, langue: langue, valeurs: valeurs),
      quitter: () => _aller(Etape.accueil),
      sessionFermee: () => _fermerSession(session),
    );
    _changer();
    await gestion!.charger();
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
        // Une autre personne a pu gérer une tontine sur ce téléphone.
        gerees = const [];
        await base.ecrireReglage('gerees', '[]');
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
