import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../reseau/api.dart';
import '../reseau/ecran_serveur.dart';
import '../temps/dakar.dart';
import '../tontines/types.dart';
import '../voix/messages.dart';
import '../voix/micro.dart';
import '../voix/voix.dart';
import 'brouillon.dart';

enum EtapeCreation {
  /// Une tontine commencée attend sur ce téléphone.
  reprise,
  type,
  image,
  nom,
  nomCategorie,
  montant,
  frequence,
  debut,
  duree,
  regle,
  membres,

  /// « Une autre catégorie ? »
  autre,
  resume,
  creee,
}

typedef _Position = (EtapeCreation, int);

/// Crée une tontine, une question par écran. Tout reste sur le téléphone jusqu'au
/// résumé : le serveur reçoit la tontine entière, ou rien.
class Creation extends EcranServeur {
  Creation({
    required super.api,
    required super.session,
    required super.dire,
    required super.quitter,
    required super.sessionFermee,
    required this.voix,
    required this.micro,
    required this.garder,
    required this.terminer,
    String? commencee,
    DateTime Function()? maintenant,
  }) : _maintenant = maintenant ?? DateTime.now {
    if (commencee == null || commencee.isEmpty) return;
    try {
      brouillon = BrouillonTontine.fromJson(
        jsonDecode(commencee) as Map<String, Object?>,
      );
      etape = EtapeCreation.reprise;
    } catch (e) {
      // Écrit par une autre version de l'application : on repart de zéro.
      debugPrint('brouillon illisible : $e');
    }
  }

  static const secondesNom = 10;
  static const secondesRegle = 30;
  static const _joursMax = 365;

  final Voix voix;
  final Micro micro;

  /// Écrit le brouillon sur le téléphone. Vide : l'effacer.
  final Future<void> Function(String) garder;

  /// Ouvre la tontine créée.
  final void Function(String id) terminer;
  final DateTime Function() _maintenant;

  BrouillonTontine brouillon = BrouillonTontine();
  EtapeCreation etape = EtapeCreation.type;
  int _index = 0;

  /// « Autres possibilités » a été touché.
  bool tousLesTypes = false;

  /// Personnes à proposer. Vide tant que la liste n'est pas arrivée.
  List<Membre>? personnes;
  final photos = <String, Uint8List>{};

  bool enregistre = false;
  bool _microOccupe = false;
  Timer? _finDuSon;

  /// La tontine créée est restée en brouillon, faute de membres.
  bool resteBrouillon = false;
  bool _deja = false;

  BrouillonCategorie get categorie => brouillon.categories[_index];
  int get numero => _index + 1;
  bool get plusieurs => brouillon.categories.length > 1;
  DateTime get aujourdhui =>
      DateTime.parse('${jourDeDakar(_maintenant())}T00:00:00Z');

  /// Le nom ou la règle de l'écran en cours.
  Dit get dit => switch (etape) {
    EtapeCreation.nomCategorie => categorie.nom,
    EtapeCreation.regle => categorie.regle,
    _ => brouillon.nom,
  };

  @override
  Message get messageEcran => switch (etape) {
    EtapeCreation.reprise => Message.reprendreCreation,
    EtapeCreation.type => Message.choisirType,
    EtapeCreation.image => Message.choisirImage,
    EtapeCreation.nom => Message.direNom,
    EtapeCreation.nomCategorie => Message.direNomCategorie,
    EtapeCreation.montant => Message.choisirMontant,
    EtapeCreation.frequence => Message.choisirFrequence,
    EtapeCreation.debut => Message.choisirDebut,
    EtapeCreation.duree => Message.choisirDuree,
    EtapeCreation.regle => Message.direRegle,
    EtapeCreation.membres => Message.choisirMembres,
    EtapeCreation.autre => Message.autreCategorie,
    EtapeCreation.resume =>
      brouillon.peutDemarrer ? Message.resume : Message.resumeBrouillon,
    EtapeCreation.creee =>
      _deja
          ? Message.dejaCreee
          : resteBrouillon
          ? Message.brouillonGarde
          : Message.tontineCreee,
  };

  @override
  Map<String, String> get valeurs => {
    'resume': _resumeDit,
    'numero': '$numero',
  };

  /// Un nom seulement dit à la voix se réécoute avant le résumé.
  @override
  Future<void> ecouter() => dire(
    message,
    valeurs,
    avant:
        etape == EtapeCreation.resume &&
            erreur == null &&
            brouillon.nom.texte.trim().isEmpty
        ? brouillon.nom.son
        : null,
  );

  String get _resumeDit => [
    if (brouillon.nom.texte.trim() case final nom when nom.isNotEmpty) '$nom.',
    for (final (i, c) in brouillon.categories.indexed)
      if (_suite.where((p) => p.$2 == i && _parCategorie(p.$1)).every(_complet))
        [
          if (plusieurs)
            c.nom.texte.trim().isEmpty
                ? 'Catégorie ${i + 1}.'
                : 'Catégorie ${i + 1}, ${c.nom.texte.trim()}.',
          '${c.type!.nom}.',
          // Sans espace dans le nombre : la voix le lit d'un seul coup.
          'Chaque personne donne ${c.montant} francs,',
          '${c.frequence!.enClair(c.intervalle).toLowerCase()},',
          'à partir du ${dateEnFrancais(c.debut!)}.',
          if (c.type!.garde) 'L’argent est gardé ${enMois(c.duree!)}.',
          c.nombre > 1 ? '${c.nombre} personnes.' : 'Une seule personne.',
        ].join(' '),
  ].join(' ');

  @override
  void dispose() {
    _finDuSon?.cancel();
    if (enregistre || _microOccupe) unawaited(micro.annuler());
    super.dispose();
  }

  // ---- Passer d'une question à l'autre ----

  static bool _parCategorie(EtapeCreation e) => switch (e) {
    EtapeCreation.image ||
    EtapeCreation.nom ||
    EtapeCreation.autre ||
    EtapeCreation.resume => false,
    _ => true,
  };

  /// Toutes les questions de cette tontine, dans l'ordre.
  List<_Position> get _suite => [
    for (final (i, c) in brouillon.categories.indexed) ...[
      (EtapeCreation.type, i),
      if (i == 0) ...[(EtapeCreation.image, 0), (EtapeCreation.nom, 0)],
      if (plusieurs) (EtapeCreation.nomCategorie, i),
      (EtapeCreation.montant, i),
      (EtapeCreation.frequence, i),
      (EtapeCreation.debut, i),
      if (c.type?.garde ?? false) (EtapeCreation.duree, i),
      if (c.type == TypeTontine.libre) (EtapeCreation.regle, i),
      (EtapeCreation.membres, i),
    ],
    (EtapeCreation.autre, 0),
  ];

  bool _complet(_Position p) {
    final c = brouillon.categories[p.$2];
    return switch (p.$1) {
      EtapeCreation.type => c.type != null,
      EtapeCreation.image => brouillon.image != null,
      EtapeCreation.nom => !brouillon.nom.vide,
      EtapeCreation.nomCategorie => !c.nom.vide,
      EtapeCreation.montant => c.montant > 0,
      EtapeCreation.frequence => c.frequence != null,
      // Un brouillon a pu attendre : une date passée est à choisir de nouveau.
      EtapeCreation.debut => c.debut != null && !c.debut!.isBefore(aujourdhui),
      EtapeCreation.duree => c.duree != null,
      EtapeCreation.regle => !c.regle.vide,
      EtapeCreation.membres => c.membresVus && c.nombre > 0,
      EtapeCreation.autre => brouillon.autreVu,
      _ => true,
    };
  }

  /// Part des questions déjà répondues, entre 0 et 1.
  double get avancement {
    final suite = _suite;
    return suite.where(_complet).length / suite.length;
  }

  bool get peutContinuer =>
      !occupe &&
      !enregistre &&
      (etape == EtapeCreation.membres
          ? categorie.nombre > 0
          : _complet((etape, _index)));

  void _aller(EtapeCreation suivante, [int index = 0]) {
    if (ferme) return;
    etape = suivante;
    _index = index;
    erreur = null;
    annoncer();
  }

  void _allerPlusLoin() {
    final manque = _suite.where((p) => !_complet(p)).firstOrNull;
    if (manque == null) return _aller(EtapeCreation.resume);
    _aller(manque.$1, manque.$2);
  }

  void _change() {
    erreur = null;
    unawaited(_ecrire());
    changer();
  }

  Future<void> _ecrire() => garder(jsonEncode(brouillon.toJson()));

  void continuer() {
    if (!peutContinuer) return;
    if (etape == EtapeCreation.membres) {
      categorie.membresVus = true;
      unawaited(_ecrire());
    }
    _allerPlusLoin();
  }

  void revenir() {
    if (occupe) return;
    if (enregistre) {
      _finDuSon?.cancel();
      enregistre = false;
      unawaited(micro.annuler());
    }
    switch (etape) {
      case EtapeCreation.reprise:
        return quitter();
      case EtapeCreation.creee:
        return terminer(brouillon.id);
      case EtapeCreation.resume:
        brouillon.autreVu = false;
        return _aller(EtapeCreation.autre);
      default:
    }
    final suite = _suite;
    // Une réponse changée depuis le résumé y ramène.
    if (suite.every(_complet)) return _aller(EtapeCreation.resume);
    if (etape == EtapeCreation.type && _index > 0) {
      // La catégorie qui vient d'être ajoutée est abandonnée.
      return retirerCategorie(_index);
    }
    final ici = suite.indexOf((etape, _index));
    if (ici <= 0) return quitter();
    _aller(suite[ici - 1].$1, suite[ici - 1].$2);
  }

  /// Depuis le résumé, toucher une réponse permet de la changer.
  void modifier(EtapeCreation question, int index) {
    if (occupe || etape != EtapeCreation.resume) return;
    _aller(question, index);
  }

  void reprendre() => _allerPlusLoin();

  void recommencer() {
    brouillon = BrouillonTontine();
    unawaited(garder(''));
    _aller(EtapeCreation.type);
  }

  void ajouterCategorie() {
    if (brouillon.categories.length >= categoriesMax) return;
    brouillon.categories.add(BrouillonCategorie());
    brouillon.autreVu = false;
    tousLesTypes = false;
    unawaited(_ecrire());
    _allerPlusLoin();
  }

  void pasDAutreCategorie() {
    brouillon.autreVu = true;
    unawaited(_ecrire());
    _allerPlusLoin();
  }

  void retirerCategorie(int index) {
    if (!plusieurs || occupe) return;
    brouillon.categories.removeAt(index);
    _index = 0;
    unawaited(_ecrire());
    if (etape != EtapeCreation.resume) return _aller(EtapeCreation.autre);
    _aller(EtapeCreation.resume);
  }

  // ---- Réponses ----

  /// Montre le choix et le dit.
  void _choisir(void Function() choix, Message message) {
    choix();
    _change();
    unawaited(dire(message, valeurs));
  }

  void choisirType(TypeTontine type) =>
      _choisir(() => categorie.type = type, type.message);

  void montrerTousLesTypes() {
    tousLesTypes = true;
    changer();
  }

  void choisirImage(String image) {
    brouillon.image = image;
    _change();
  }

  void choisirCouleur(String couleur) {
    brouillon.couleur = couleur;
    _change();
  }

  void ecrire(String texte) {
    dit.texte = texte;
    _change();
  }

  void ajouterMontant(int valeur) {
    if (categorie.montant + valeur > montantMax) return;
    categorie.montant += valeur;
    _change();
  }

  void effacerMontant() {
    categorie.montant = 0;
    _change();
  }

  void choisirFrequence(Frequence f) =>
      _choisir(() => categorie.frequence = f, f.message);

  void changerIntervalle(int plus) {
    categorie.intervalle = (categorie.intervalle + plus).clamp(1, _joursMax);
    _change();
  }

  void choisirDebut(DateTime jour) {
    final dernier = aujourdhui.add(const Duration(days: _joursMax));
    if (jour.isBefore(aujourdhui) || jour.isAfter(dernier)) return;
    categorie.debut = jour;
    _change();
  }

  void choisirDuree(int mois) =>
      _choisir(() => categorie.duree = mois, switch (mois) {
        3 => Message.troisMois,
        6 => Message.sixMois,
        _ => Message.unAn,
      });

  void basculerMoi() {
    categorie.moi = !categorie.moi;
    _change();
  }

  void basculerPersonne(String id) {
    if (!categorie.personnes.remove(id)) categorie.personnes.add(id);
    _change();
  }

  // ---- Voix ----

  /// Un appui commence, un autre arrête. Le son est rejoué aussitôt.
  Future<void> basculerMicro() async {
    if (_microOccupe || occupe) return;
    _microOccupe = true;
    try {
      if (enregistre) return await _arreterMicro();
      // Sinon le micro enregistrerait la voix de l'application.
      await voix.taire();
      final parti = await micro.demarrer();
      if (ferme) return unawaited(micro.annuler());
      if (!parti) {
        erreur = Message.microRefuse;
        return annoncer();
      }
      enregistre = true;
      erreur = null;
      _finDuSon = Timer(
        Duration(
          seconds: etape == EtapeCreation.regle ? secondesRegle : secondesNom,
        ),
        basculerMicro,
      );
      changer();
    } finally {
      _microOccupe = false;
    }
  }

  Future<void> _arreterMicro() async {
    _finDuSon?.cancel();
    enregistre = false;
    final cible = dit;
    final son = await micro.arreter();
    if (ferme) return;
    if (son == null) {
      erreur = Message.sonVide;
      return annoncer();
    }
    cible.son = son;
    _change();
    await voix.jouer(son);
  }

  Future<void> reecouter() async {
    if (dit.son case final son? when !enregistre) await voix.jouer(son);
  }

  void effacerSon() {
    dit.son = null;
    _change();
  }

  // ---- Serveur ----

  void ouvrir() {
    annoncer();
    unawaited(chargerPersonnes(discret: true));
  }

  /// Sans Internet, la création continue ; la liste se redemande à l'écran des
  /// membres.
  Future<void> chargerPersonnes({bool discret = false}) async {
    if (!discret) return demander(_chargerPersonnes);
    try {
      await _chargerPersonnes();
    } on ErreurApi catch (e) {
      debugPrint('connaissances : $e');
      if (e.statut == 401 && !ferme) sessionFermee();
    } on Exception catch (e) {
      debugPrint('connaissances : $e');
    }
  }

  Future<void> _chargerPersonnes() async {
    final liste = await api.connaissances(session);
    if (ferme) return;
    personnes = liste;
    // Une personne partie depuis ne peut plus être choisie.
    final connues = {for (final p in liste) p.id};
    for (final c in brouillon.categories) {
      c.personnes.retainAll(connues);
    }
    erreur = null;
    changer();
    unawaited(_chargerPhotos(liste));
  }

  Future<void> _chargerPhotos(List<Membre> liste) async {
    for (final p in liste) {
      if (ferme) return;
      if (!p.aUnePhoto || photos.containsKey(p.id)) continue;
      try {
        photos[p.id] = await api.photoDuMembre(session, p.id);
        changer();
      } on Exception catch (e) {
        debugPrint('photo : $e');
      }
    }
  }

  Future<void> creer() => demander(() async {
    // Le téléphone a pu passer minuit sur le résumé.
    if (!_suite.every(_complet)) return _allerPlusLoin();
    try {
      resteBrouillon =
          await api.creerTontine(session, brouillon.pourLeServeur()) == 'draft';
    } on ErreurApi catch (e) {
      switch (e.code) {
        case 'deja_creee':
          // Créée par un premier envoi dont la réponse s'était perdue.
          _deja = true;
        case 'date_passee':
          final i = brouillon.categories.indexWhere(
            (c) => c.debut!.isBefore(aujourdhui),
          );
          _aller(EtapeCreation.debut, i < 0 ? 0 : i);
          erreur = Message.datePassee;
          return annoncer();
        case 'membre_introuvable':
          await _chargerPersonnes();
          _aller(EtapeCreation.membres);
          erreur = Message.membreParti;
          return annoncer();
        default:
          rethrow;
      }
    }
    await garder('');
    _aller(EtapeCreation.creee);
  });
}

String enMois(int mois) => mois == 12 ? '1 an' : '$mois mois';
