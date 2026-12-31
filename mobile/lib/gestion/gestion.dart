import 'dart:async';

import 'package:flutter/foundation.dart';

import '../entree/entree.dart' show prefixeQr;
import '../reseau/api.dart';
import '../reseau/ecran_serveur.dart';
import '../tontines/ma_tontine.dart';
import '../voix/messages.dart';

enum EtapeGestion { membres, fiche, code, entre, confirmerBlocage, bloque }

/// Ce que fait le gérant : montrer son QR code à un membre, ou bloquer un
/// téléphone perdu.
class Gestion extends EcranServeur {
  Gestion({
    required super.api,
    required super.session,
    required super.dire,
    required super.quitter,
    required super.sessionFermee,
    required this.tontine,
    required this.ouvrirMaParticipation,
  });

  static const _entreDeuxQuestions = 3;

  final MaTontine tontine;

  /// Le gérant a touché sa propre ligne.
  final VoidCallback ouvrirMaParticipation;

  EtapeGestion etape = EtapeGestion.membres;

  /// Vide tant que la liste n'est pas arrivée.
  List<Membre>? membres;
  final photos = <String, Uint8List>{};
  Membre? choisi;

  Invitation? invitation;
  bool scanne = false;
  bool perime = false;
  int resteS = 0;

  Timer? _horloge;

  bool get peutBloquer => choisi!.entre && tontine.peutBloquer;
  bool get vide => membres?.isEmpty ?? false;
  String get texteQr => '$prefixeQr${invitation!.jeton}';

  @override
  Message get messageEcran => switch (etape) {
    EtapeGestion.membres =>
      vide
          ? Message.aucunMembre
          : tontine.peutInviter
          ? Message.membres
          : Message.listeMembres,
    EtapeGestion.fiche =>
      tontine.peutInviter ? Message.ficheMembre : Message.etatMembre,
    EtapeGestion.code =>
      perime
          ? Message.codePerime
          : scanne
          ? Message.codeScanne
          : Message.montrerCode,
    EtapeGestion.entre => Message.membreEntre,
    EtapeGestion.confirmerBlocage => Message.confirmerBlocage,
    EtapeGestion.bloque => Message.membreBloque,
  };

  @override
  Map<String, String> get valeurs => {'prenom': ?choisi?.prenom};

  @override
  void dispose() {
    _horloge?.cancel();
    super.dispose();
  }

  void _aller(EtapeGestion suivante) {
    if (ferme) return;
    _horloge?.cancel();
    etape = suivante;
    erreur = null;
    annoncer();
  }

  // ---- Liste ----

  Future<void> charger() => demander(() async {
    final liste = await api.membres(session, tontine.id);
    membres = liste;
    _aller(EtapeGestion.membres);
    unawaited(_chargerPhotos(liste));
  });

  /// Une photo absente laisse la silhouette.
  Future<void> _chargerPhotos(List<Membre> liste) async {
    for (final m in liste) {
      if (ferme) return;
      if (!m.aUnePhoto || photos.containsKey(m.id)) continue;
      try {
        photos[m.id] = await api.photoDuMembre(session, m.id);
        changer();
      } on Exception catch (e) {
        debugPrint('photo : $e');
      }
    }
  }

  void choisir(Membre membre) {
    if (occupe) return;
    // Son propre téléphone ne se bloque pas ici : le gérant ne pourrait plus se
    // faire un nouveau code.
    if (membre.moi) return ouvrirMaParticipation();
    choisi = membre;
    _aller(EtapeGestion.fiche);
  }

  void revenir() {
    if (occupe) return;
    switch (etape) {
      case EtapeGestion.membres:
        quitter();
      case EtapeGestion.code || EtapeGestion.confirmerBlocage:
        _aller(EtapeGestion.fiche);
      case EtapeGestion.fiche || EtapeGestion.entre || EtapeGestion.bloque:
        // Le statut du membre a pu changer.
        unawaited(charger());
    }
  }

  // ---- QR code ----

  Future<void> inviter() => demander(() async {
    final nouvelle = await api.inviter(session, choisi!.id);
    if (ferme) return;
    invitation = nouvelle;
    scanne = perime = false;
    _aller(EtapeGestion.code);
    final fin = DateTime.now().add(nouvelle.duree);
    resteS = nouvelle.duree.inSeconds;
    _horloge = Timer.periodic(const Duration(seconds: 1), (h) {
      // L'heure de fin compte, car le téléphone endormi arrête le minuteur.
      resteS = fin.difference(DateTime.now()).inSeconds;
      if (resteS <= 0 && !scanne) return _perimer();
      changer();
      if (h.tick % _entreDeuxQuestions == 0) unawaited(_suivre(nouvelle));
    });
  });

  void _perimer() {
    _horloge?.cancel();
    perime = true;
    annoncer();
  }

  /// Demande au serveur si le membre a scanné, puis s'il est entré.
  Future<void> _suivre(Invitation suivie) async {
    final String etat;
    try {
      etat = await api.etatInvitation(session, choisi!.id);
    } on Exception catch (e) {
      debugPrint('invitation non suivie : $e');
      return;
    }
    if (ferme || etape != EtapeGestion.code || invitation != suivie || perime) {
      return;
    }
    switch (etat) {
      case 'entree':
        _aller(EtapeGestion.entre);
      case 'perimee':
        _perimer();
      case 'scannee' when !scanne:
        scanne = true;
        annoncer();
    }
  }

  // ---- Téléphone perdu ----

  void demanderBlocage() {
    if (!occupe) _aller(EtapeGestion.confirmerBlocage);
  }

  Future<void> bloquer() => demander(() async {
    await api.bloquerMembre(session, choisi!.id);
    choisi = choisi!.bloque();
    _aller(EtapeGestion.bloque);
  });
}
