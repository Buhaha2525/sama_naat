import 'dart:async';

import 'package:flutter/foundation.dart';

import '../entree/entree.dart' show prefixeQr;
import '../reseau/api.dart';
import '../voix/messages.dart';

enum EtapeGestion { membres, fiche, code, entre, confirmerBlocage, bloque }

/// Ce que fait le gérant : montrer son QR code à un membre, ou bloquer un
/// téléphone perdu.
class Gestion extends ChangeNotifier {
  Gestion({
    required this.api,
    required this.session,
    required this.tontines,
    required this.dire,
    required this.quitter,
    required this.sessionFermee,
  });

  static const _entreDeuxQuestions = 3;

  final Api api;
  final String session;
  final List<TontineGeree> tontines;
  final Future<void> Function(Message, Map<String, String> valeurs) dire;
  final VoidCallback quitter;

  /// Le téléphone du gérant a lui-même été bloqué.
  final VoidCallback sessionFermee;

  EtapeGestion etape = EtapeGestion.membres;
  Message? erreur;
  bool occupe = false;

  /// Vide tant que la liste n'est pas arrivée.
  Map<TontineGeree, List<Membre>>? membres;
  final photos = <String, Uint8List>{};
  Membre? choisi;
  TontineGeree? _tontine;

  Invitation? invitation;
  bool scanne = false;
  bool perime = false;
  int resteS = 0;

  Timer? _horloge;
  var _ferme = false;

  bool get peutBloquer => choisi!.entre && _tontine!.peutBloquer;
  bool get vide => membres?.values.every((l) => l.isEmpty) ?? false;
  String get texteQr => '$prefixeQr${invitation!.jeton}';

  Message get message =>
      erreur ??
      switch (etape) {
        EtapeGestion.membres => vide ? Message.aucunMembre : Message.membres,
        EtapeGestion.fiche => Message.ficheMembre,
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

  Map<String, String> get valeurs => {'prenom': ?choisi?.prenom};

  Future<void> ecouter() => dire(message, valeurs);

  @override
  void dispose() {
    _ferme = true;
    _horloge?.cancel();
    super.dispose();
  }

  void _changer() {
    if (!_ferme) notifyListeners();
  }

  void _annoncer() {
    if (_ferme) return;
    _changer();
    unawaited(ecouter());
  }

  void _aller(EtapeGestion suivante) {
    if (_ferme) return;
    _horloge?.cancel();
    etape = suivante;
    erreur = null;
    _annoncer();
  }

  /// Une demande à la fois. Rien ne change à l'écran si elle échoue.
  Future<void> _demander(Future<void> Function() action) async {
    if (occupe || _ferme) return;
    occupe = true;
    _changer();
    try {
      await action();
    } on ErreurApi catch (e) {
      debugPrint('$e');
      if (_ferme) return;
      if (e.statut == 401) return sessionFermee();
      erreur = e.code == 'interdit' ? Message.interdit : Message.panne;
      _annoncer();
    } on Exception catch (e) {
      debugPrint('$e');
      erreur = estHorsLigne(e) ? Message.pasInternet : Message.panne;
      _annoncer();
    } finally {
      occupe = false;
      _changer();
    }
  }

  // ---- Liste ----

  Future<void> charger() => _demander(() async {
    final liste = {
      for (final t in tontines)
        // Son propre téléphone ne se bloque pas ici : le gérant ne pourrait
        // plus se faire un nouveau code.
        t: [
          for (final m in await api.membres(session, t.id))
            if (!m.moi) m,
        ],
    };
    membres = liste;
    _aller(EtapeGestion.membres);
    unawaited(_chargerPhotos(liste.values.expand((l) => l).toList()));
  });

  /// Une photo absente laisse la silhouette.
  Future<void> _chargerPhotos(List<Membre> liste) async {
    for (final m in liste) {
      if (_ferme) return;
      if (!m.aUnePhoto || photos.containsKey(m.id)) continue;
      try {
        photos[m.id] = await api.photoDuMembre(session, m.id);
        _changer();
      } on Exception catch (e) {
        debugPrint('photo : $e');
      }
    }
  }

  void choisir(TontineGeree tontine, Membre membre) {
    if (occupe) return;
    _tontine = tontine;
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

  Future<void> inviter() => _demander(() async {
    final nouvelle = await api.inviter(session, choisi!.id);
    if (_ferme) return;
    invitation = nouvelle;
    scanne = perime = false;
    _aller(EtapeGestion.code);
    final fin = DateTime.now().add(nouvelle.duree);
    resteS = nouvelle.duree.inSeconds;
    _horloge = Timer.periodic(const Duration(seconds: 1), (h) {
      // L'heure de fin compte, car le téléphone endormi arrête le minuteur.
      resteS = fin.difference(DateTime.now()).inSeconds;
      if (resteS <= 0 && !scanne) return _perimer();
      _changer();
      if (h.tick % _entreDeuxQuestions == 0) unawaited(_suivre(nouvelle));
    });
  });

  void _perimer() {
    _horloge?.cancel();
    perime = true;
    _annoncer();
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
    if (_ferme ||
        etape != EtapeGestion.code ||
        invitation != suivie ||
        perime) {
      return;
    }
    switch (etat) {
      case 'entree':
        _aller(EtapeGestion.entre);
      case 'perimee':
        _perimer();
      case 'scannee' when !scanne:
        scanne = true;
        _annoncer();
    }
  }

  // ---- Téléphone perdu ----

  void demanderBlocage() {
    if (!occupe) _aller(EtapeGestion.confirmerBlocage);
  }

  Future<void> bloquer() => _demander(() async {
    await api.bloquerMembre(session, choisi!.id);
    choisi = choisi!.bloque();
    _aller(EtapeGestion.bloque);
  });
}
